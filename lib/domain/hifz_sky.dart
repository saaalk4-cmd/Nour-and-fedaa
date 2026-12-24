import 'dart:convert';
import 'dart:math';

import 'arabic_digits.dart';

/// فهرس سور الحفظ (assets/content/surah_index.json): اسم كل سورة، والسور التي
/// تُتلى في كل درس بترتيبها.
class SurahIndex {
  const SurahIndex({required this.names, required this.lessons});

  /// رقم السورة ← اسمها بلا كلمة «سورة».
  final Map<int, String> names;

  /// معرّف الدرس ← أرقام سوره. أولها سورة الدرس التي تُراجَع معه.
  final Map<String, List<int>> lessons;

  /// ترتيب الحفظ المعتاد للصغار: الفاتحة، ثم من الناس صعودًا إلى النبأ.
  List<int> get order => [
        if (names.containsKey(1)) 1,
        ...names.keys.where((n) => n != 1).toList()
          ..sort((a, b) => b.compareTo(a)),
      ];

  factory SurahIndex.fromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return SurahIndex(
      names: {
        for (final r in j['surahs'] as List)
          (r as List)[0] as int: r[1] as String
      },
      lessons: {
        for (final e in (j['lessons'] as Map<String, dynamic>).entries)
          e.key: (e.value as List).cast<int>()
      },
    );
  }
}

/// ما تدرّب عليه الطفل في «سماء حفظي» نفسها، أو بالتسميع، أو بلعبة «أكمل الآية».
/// أيام الدروس محفوظة مع الدروس، فلا تُكرَّر هنا. يُحفظ على الجهاز فقط، ويُحذف
/// مع الطفل.
class HifzLog {
  const HifzLog({
    this.days = const {},
    this.parts = const {},
    this.last = const {},
  });

  /// رقم السورة ← الأيام (yyyy-MM-dd) بلا تكرار، الأحدث آخرًا.
  final Map<int, List<String>> days;

  /// السورة الطويلة ← مقاطعها ([surahParts]، أولها 0) التي سمعها الطفل أو
  /// سمّعها كاملة مرة على الأقل.
  final Map<int, Set<int>> parts;

  /// السورة الطويلة ← المقطع الذي كان فيه آخر مرة، فيعود إليه ([whole] = كلها).
  final Map<int, int> last;

  /// يكفي هذا القدر من الأيام لكل سورة، فلا يكبر السجل مع السنين.
  static const keep = 60;

  /// السورة كلها بدل مقطع منها.
  static const whole = -1;

  static String key(int childId) => 'hifz_$childId';

  bool has(int surah, String day) => days[surah]?.contains(day) ?? false;

  HifzLog add(int surah, String day) {
    if (has(surah, day)) return this;
    final list = [...?days[surah], day];
    return HifzLog(
      days: {
        ...days,
        surah: list.length > keep ? list.sublist(list.length - keep) : list,
      },
      parts: parts,
      last: last,
    );
  }

  HifzLog addParts(int surah, Iterable<int> done) {
    final all = {...?parts[surah], ...done};
    if (all.length == (parts[surah]?.length ?? 0)) return this;
    return HifzLog(days: days, parts: {...parts, surah: all}, last: last);
  }

  HifzLog at(int surah, int part) => last[surah] == part
      ? this
      : HifzLog(days: days, parts: parts, last: {...last, surah: part});

  String encode() => jsonEncode({
        'v': 1,
        'days': {for (final e in days.entries) '${e.key}': e.value},
        'parts': {
          for (final e in parts.entries) '${e.key}': e.value.toList()..sort()
        },
        'last': {for (final e in last.entries) '${e.key}': e.value},
      });

  static HifzLog decode(String? raw) {
    if (raw == null) return const HifzLog();
    try {
      final j = jsonDecode(raw) as Map;
      Map<int, T> read<T extends Object>(String key, T? Function(Object?) of) =>
          {
            for (final e in ((j[key] as Map?) ?? const {}).entries)
              if (int.tryParse('${e.key}') case final int n)
                if (of(e.value) case final T v) n: v
          };
      return HifzLog(
        days: read('days', (v) => (v as List).whereType<String>().toList()),
        parts: read('parts', (v) => (v as List).whereType<int>().toSet()),
        last: read('last', (v) => v is int ? v : null),
      );
    } catch (_) {
      return const HifzLog();
    }
  }
}

/// سورة في «سماء حفظي»: فانوس يزيد نوره بأيام التدريب (وبمقاطعها إن كانت
/// طويلة)، وعليه ختم الحفظ حين يسمعها ولي الأمر من طفله غيبًا. التطبيق نفسه
/// لا يحكم على حفظ الطفل.
class SurahLight {
  const SurahLight({
    required this.surah,
    required this.name,
    required this.ayahs,
    this.days = 0,
    this.done = const {},
    this.lastPart,
    this.sealedOn,
    this.dueLesson,
  });

  final int surah;
  final String name;
  final int ayahs;

  /// الأيام المختلفة التي تدرّب فيها على السورة. الأيام لا المرات: قليل متكرر
  /// يثبت أكثر من كثير في يوم واحد.
  final int days;

  /// مقاطع السورة الطويلة ([surahParts]، أولها 0) التي أتمّها.
  final Set<int> done;

  /// المقطع الذي كان فيه آخر مرة (null = لم يفتحها بعد).
  final int? lastPart;

  /// يوم ختمها ولي الأمر (null = لم تُختم).
  final DateTime? sealedOn;

  /// درسها المستحق في «مراجعة اليوم» إن وُجد.
  final String? dueLesson;

  /// بعد هذا العدد من الأيام يكتمل النور.
  static const fullAfter = 7;

  /// عدد مقاطعها (0 = سورة قصيرة لا تُقسَّم).
  int get parts => surahParts(ayahs).length;
  int get partsLeft => max(0, parts - done.length);

  /// أتمّ بعض مقاطعها لا كلها.
  bool get midway => done.isNotEmpty && partsLeft > 0;

  bool get sealed => sealedOn != null;
  bool get started => sealed || days > 0;

  /// السورة الطويلة لا يكتمل نورها بتكرار مقطع واحد منها.
  bool get full => sealed || (days >= fullAfter && partsLeft == 0);

  /// قوة النور من 0 (مطفأ) إلى 1 (كامل). أول يوم يُرى فرقه بوضوح.
  double get glow {
    if (full) return 1;
    if (days == 0) return 0;
    final byDays = (min(days, fullAfter) - 1) / (fullAfter - 1);
    final byParts = parts == 0 ? 1.0 : done.length / parts;
    return 0.3 + 0.6 * min(byDays, byParts);
  }

  /// حالها في كلمات قصيرة، للطفل ولقارئ الشاشة.
  String get status => sealed
      ? 'عليها ختم الحفظ'
      : days == 0
          ? 'لم تبدأ بعد'
          : 'تدرّبت عليها ${dayCount(days)}'
              '${midway ? '، وأتممت ${partsOf(this)}' : ''}';
}

/// سماء الحفظ كلها، بترتيب العرض.
class HifzSky {
  const HifzSky(this.lights, {this.current});

  final List<SurahLight> lights;

  /// سورة حصة اليوم (null = ليس في الحصة سورة).
  final int? current;

  int get started => lights.where((l) => l.started).length;
  int get sealed => lights.where((l) => l.sealed).length;

  /// ختم ولي الأمر كل السور: الفاتحة وجزء عمّ كاملًا.
  bool get complete => lights.isNotEmpty && sealed == lights.length;

  /// يوم آخر ختم: تاريخ شهادة الجزء حين يكتمل.
  DateTime? get lastSeal => [
        for (final l in lights)
          if (l.sealedOn case final d?) d
      ].fold(null, (a, d) => a == null || d.isAfter(a) ? d : a);

  SurahLight? bySurah(int n) {
    for (final l in lights) {
      if (l.surah == n) return l;
    }
    return null;
  }
}

/// مقاطع الحفظ في سورة من [ayahs] آية: خمس آيات في كل مقطع، والمقطع الأخير
/// يضم آية أو آيتين زائدتين. السورة القصيرة (10 آيات فأقل) لا تُقسَّم.
List<(int, int)> surahParts(int ayahs, {int size = 5}) {
  if (ayahs <= 10) return const [];
  final out = <(int, int)>[];
  for (var from = 1; from <= ayahs;) {
    final left = ayahs - from + 1;
    final to = left <= size + 2 ? ayahs : from + size - 1;
    out.add((from, to));
    from = to + 1;
  }
  return out;
}

/// «يومًا واحدًا / يومين / 3 أيام / 11 يومًا».
String dayCount(int n) => switch (n) {
      1 => 'يومًا واحدًا',
      2 => 'يومين',
      >= 3 && <= 10 => '${displayDigits(n)} أيام',
      _ => '${displayDigits(n)} يومًا',
    };

/// عدد مقاطع سورة طويلة: «مقطعين»، «8 مقاطع» (لا تزيد على تسعة).
String partCount(int n) => n == 2 ? 'مقطعين' : '${displayDigits(n)} مقاطع';

/// ما أتمّه منها: «مقطعًا من مقطعين»، «3 من 8 مقاطع».
String partsOf(SurahLight l) {
  final done = switch (l.done.length) {
    1 => 'مقطعًا',
    2 => 'مقطعين',
    final n => displayDigits(n),
  };
  return '$done من ${partCount(l.parts)}';
}

/// «24/12/2026».
String shortDate(DateTime d) => displayDigits('${d.day}/${d.month}/${d.year}');

/// «3 آيات / 11 آية»: أقصر سور القائمة ثلاث آيات.
String ayahCount(int n) =>
    n <= 10 ? '${displayDigits(n)} آيات' : '${displayDigits(n)} آية';
