import 'dart:convert';

import 'age_band.dart';
import 'arabic_digits.dart';
import 'hijri.dart';

/// يحدد سطر اليوم في البطاقة: أيام عيد، أو أيام متتالية، أو يوم واحد.
enum OccasionKind { eid, days, day }

/// عمل طيب يعلّم عليه الطفل في المناسبة (بلا وعود بأجر محدد).
class OccasionDeed {
  const OccasionDeed(this.emoji, this.text);

  final String emoji;
  final String text;
}

/// مناسبة من السنة الهجرية: العيدان، والعشر من ذي الحجة، وعرفة، وعاشوراء.
/// لا تظهر للأطفال إلا بعد موافقة المراجع الشرعي، مثل القصص.
class Occasion {
  const Occasion({
    required this.id,
    required this.title,
    required this.emoji,
    required this.kind,
    required this.month,
    required this.from,
    required this.to,
    required this.bands,
    required this.intro,
    required this.hadith,
    required this.deeds,
    required this.sourceType,
    required this.sourceNote,
    required this.contentVerified,
    this.story,
  });

  final String id;
  final String title;
  final String emoji;
  final OccasionKind kind;

  /// الشهر الهجري وأيام ظهور المناسبة فيه (من، إلى).
  final int month;
  final int from;
  final int to;

  final Set<AgeBand> bands;
  final String intro;

  /// معرّفات أحاديث محفوظة في assets/content/hadith.
  final List<String> hadith;
  final List<OccasionDeed> deeds;
  final String sourceType;
  final String sourceNote;
  final bool contentVerified;

  /// قصة معتمدة مرتبطة بالمناسبة (تظهر إن كانت ظاهرة لفئة الطفل).
  final String? story;

  bool visibleFor(AgeBand band) => contentVerified && bands.contains(band);

  bool covers(HijriDate h) => h.month == month && h.day >= from && h.day <= to;

  static const _ordinals = ['أول', 'ثاني', 'ثالث', 'رابع'];

  /// سطر اليوم: «أول أيام العيد»، «اليوم 3 من ذي الحجة»، «غدًا إن شاء الله».
  String dayLine(HijriDate h) => switch (kind) {
        OccasionKind.eid => h.day - from < _ordinals.length
            ? '${_ordinals[h.day - from]} أيام العيد'
            : 'من أيام العيد',
        OccasionKind.days =>
          'اليوم ${displayDigits(h.day)} من ${HijriDate.monthAfterPreposition(month)}',
        OccasionKind.day => h.day < to ? 'غدًا إن شاء الله' : 'اليوم',
      };

  /// موعدها في سنة هجرية بالتقويم الميلادي، مع تعديل الأهل للتقويم.
  ({DateTime first, DateTime last})? datesIn(int hijriYear, {int offset = 0}) {
    final a = HijriDate.toGregorian(hijriYear, month, from);
    final b = HijriDate.toGregorian(hijriYear, month, to);
    if (a == null || b == null) return null;
    return (
      first: DateTime(a.year, a.month, a.day - offset),
      last: DateTime(b.year, b.month, b.day - offset),
    );
  }

  factory Occasion.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String?;
    final title = j['title'] as String?;
    if (id == null || title == null || title.trim().isEmpty) {
      throw const FormatException('مناسبة بلا معرّف أو عنوان');
    }
    final h = j['hijri'] as Map<String, dynamic>? ?? const {};
    final month = h['month'] as int? ?? 0;
    final from = h['from'] as int? ?? 0;
    final to = h['to'] as int? ?? from;
    if (month < 1 || month > 12 || from < 1 || to < from || to > 30) {
      throw FormatException('موعد هجري غير صحيح: $id');
    }
    final kind = OccasionKind.values.asNameMap()[j['kind']];
    if (kind == null) throw FormatException('نوع غير معروف: $id');
    final deeds = [
      for (final d in (j['deeds'] as List<dynamic>? ?? const []))
        OccasionDeed((d as Map<String, dynamic>)['emoji'] as String? ?? '⭐',
            (d['text'] as String? ?? '').trim()),
    ];
    if (deeds.isEmpty || deeds.length > 8 || deeds.any((d) => d.text.isEmpty)) {
      throw FormatException('الأعمال من 1 إلى 8: $id');
    }
    final hadith = [
      for (final x in (j['hadith'] as List<dynamic>? ?? const [])) x as String,
    ];
    final source = j['source_type'] as String?;
    final note = j['source_note'] as String?;
    if (hadith.isEmpty ||
        source == null ||
        note == null ||
        note.trim().isEmpty) {
      throw FormatException('مناسبة بلا مصدر: $id');
    }
    final bands = {
      for (final b in (j['bands'] as List<dynamic>? ?? const []))
        if (AgeBand.byName(b as String) case final band?) band,
    };
    if (bands.isEmpty) throw FormatException('مناسبة بلا فئة: $id');
    final intro = (j['intro'] as String? ?? '').trim();
    if (intro.isEmpty) throw FormatException('مناسبة بلا تعريف: $id');
    return Occasion(
      id: id,
      title: title,
      emoji: j['emoji'] as String? ?? '🌙',
      kind: kind,
      month: month,
      from: from,
      to: to,
      bands: bands,
      intro: intro,
      hadith: hadith,
      deeds: deeds,
      sourceType: source,
      sourceNote: note,
      contentVerified: j['content_verified'] as bool? ?? false,
      story: j['story'] as String?,
    );
  }

  static List<Occasion> listFromJsonString(String s) => [
        for (final o in jsonDecode(s) as List<dynamic>)
          Occasion.fromJson(o as Map<String, dynamic>),
      ];
}

/// التاريخ الهجري المحلي: تقويم أم القرى مع تعديل الأهل (يوم قبل أو بعد)،
/// لأن رؤية الهلال تختلف يومًا بين البلاد أحيانًا.
class OccasionCalendar {
  OccasionCalendar._();

  /// ساعة قابلة للاستبدال في الاختبارات.
  static DateTime Function() now = DateTime.now;

  static const settingKey = 'hijri_offset';

  static int parseOffset(String? v) =>
      (int.tryParse(v ?? '') ?? 0).clamp(-1, 1);

  static HijriDate? today(int offset, [DateTime? d]) {
    final t = d ?? now();
    return HijriDate.of(DateTime(t.year, t.month, t.day + offset));
  }

  /// المناسبة الجارية اليوم من القائمة (لا تتداخل المناسبات).
  static Occasion? active(Iterable<Occasion> all, HijriDate? h) {
    if (h == null) return null;
    for (final o in all) {
      if (o.covers(h)) return o;
    }
    return null;
  }
}

/// ما علّمه الطفل في كل مناسبة، بمفتاح «المعرّف_السنة الهجرية».
/// يبقى على الهاتف فقط، ونحتفظ بسنتين (الحالية والسابقة).
class OccasionLog {
  const OccasionLog(this.marks);

  static const empty = OccasionLog({});

  final Map<String, int> marks;

  static String key(int childId) => 'occasions_$childId';

  static String _slot(String id, int year) => '${id}_$year';

  int maskOf(String id, int year) => marks[_slot(id, year)] ?? 0;

  bool done(String id, int year, int deed) =>
      maskOf(id, year) & (1 << deed) != 0;

  int countOf(String id, int year) {
    var m = maskOf(id, year), n = 0;
    while (m != 0) {
      n += m & 1;
      m >>= 1;
    }
    return n;
  }

  OccasionLog toggle(String id, int year, int deed) {
    final m = maskOf(id, year) ^ (1 << deed);
    final next = Map<String, int>.of(marks);
    if (m == 0) {
      next.remove(_slot(id, year));
    } else {
      next[_slot(id, year)] = m;
    }
    return OccasionLog(next);
  }

  String encode() => jsonEncode({'v': 1, 'o': marks});

  static final _slotPattern = RegExp(r'^[a-z0-9_]+_(\d{4})$');

  /// يتجاهل ما لا يُفهم، ويحذف ما قبل السنة الهجرية السابقة.
  static OccasionLog decode(String? raw, {required int year}) {
    if (raw == null) return empty;
    try {
      final o = (jsonDecode(raw) as Map<String, dynamic>)['o'];
      if (o is! Map<String, dynamic>) return empty;
      return OccasionLog({
        for (final e in o.entries)
          if (_slotPattern.firstMatch(e.key) case final m?)
            if (int.parse(m.group(1)!) >= year - 1 &&
                e.value is int &&
                (e.value as int) > 0 &&
                (e.value as int) < 256)
              e.key: e.value as int,
      });
    } catch (_) {
      return empty;
    }
  }
}
