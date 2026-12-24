import 'dart:convert';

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

/// أيام تدرّب فيها الطفل على سورة من «سماء حفظي» نفسها أو بالتسميع أو بلعبة
/// «أكمل الآية». أيام الدروس محفوظة مع الدروس، فلا تُكرَّر هنا.
/// تُحفظ على الجهاز فقط، وتُحذف مع الطفل.
class HifzLog {
  const HifzLog([this.days = const {}]);

  /// رقم السورة ← الأيام (yyyy-MM-dd) بلا تكرار، الأحدث آخرًا.
  final Map<int, List<String>> days;

  /// يكفي هذا القدر لكل سورة، فلا يكبر السجل مع السنين.
  static const keep = 60;

  static String key(int childId) => 'hifz_$childId';

  bool has(int surah, String day) => days[surah]?.contains(day) ?? false;

  HifzLog add(int surah, String day) {
    if (has(surah, day)) return this;
    final list = [...?days[surah], day];
    return HifzLog({
      ...days,
      surah: list.length > keep ? list.sublist(list.length - keep) : list,
    });
  }

  String encode() => jsonEncode({
        'v': 1,
        'days': {for (final e in days.entries) '${e.key}': e.value},
      });

  static HifzLog decode(String? raw) {
    if (raw == null) return const HifzLog();
    try {
      final d = (jsonDecode(raw) as Map)['days'] as Map;
      return HifzLog({
        for (final e in d.entries)
          if (int.tryParse('${e.key}') case final int n)
            n: [
              for (final x in e.value as List)
                if (x is String) x
            ],
      });
    } catch (_) {
      return const HifzLog();
    }
  }
}

/// سورة في «سماء حفظي»: فانوس يزيد نوره بأيام التدريب، وعليه ختم الحفظ حين
/// يسمعها ولي الأمر من طفله غيبًا. التطبيق نفسه لا يحكم على حفظ الطفل.
class SurahLight {
  const SurahLight({
    required this.surah,
    required this.name,
    required this.ayahs,
    this.days = 0,
    this.sealedOn,
    this.dueLesson,
  });

  final int surah;
  final String name;
  final int ayahs;

  /// الأيام المختلفة التي تدرّب فيها على السورة. الأيام لا المرات: قليل متكرر
  /// يثبت أكثر من كثير في يوم واحد.
  final int days;

  /// يوم ختمها ولي الأمر (null = لم تُختم).
  final DateTime? sealedOn;

  /// درسها المستحق في «مراجعة اليوم» إن وُجد.
  final String? dueLesson;

  /// بعد هذا العدد من الأيام يكتمل النور.
  static const fullAfter = 7;

  bool get sealed => sealedOn != null;
  bool get started => sealed || days > 0;
  bool get full => sealed || days >= fullAfter;

  /// قوة النور من 0 (مطفأ) إلى 1 (كامل). أول يوم يُرى فرقه بوضوح.
  double get glow => full
      ? 1
      : days == 0
          ? 0
          : 0.3 + 0.6 * (days - 1) / (fullAfter - 1);

  /// حالها في كلمات قصيرة، للطفل ولقارئ الشاشة.
  String get status => sealed
      ? 'عليها ختم الحفظ'
      : days > 0
          ? 'تدرّبت عليها ${dayCount(days)}'
          : 'لم تبدأ بعد';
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

/// «24/12/2026».
String shortDate(DateTime d) => displayDigits('${d.day}/${d.month}/${d.year}');

/// «3 آيات / 11 آية»: أقصر سور القائمة ثلاث آيات.
String ayahCount(int n) =>
    n <= 10 ? '${displayDigits(n)} آيات' : '${displayDigits(n)} آية';
