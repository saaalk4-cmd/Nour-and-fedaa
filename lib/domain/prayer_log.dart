import 'dart:convert';

import 'arabic_digits.dart';

/// «صلواتي»: يعلّم الطفل كل يوم على الصلوات التي صلّاها.
/// بلا نجوم ولا سلاسل ولا لوم: متابعة لعادة طيبة، والعبادة لا تُشترى بنقاط
/// اللعب، وأيام العذر لا تُحسب على أحد. أسماء الصلوات فقط، بلا نص ديني.

enum Prayer {
  fajr('الفجر', '🌅'),
  dhuhr('الظهر', '☀️'),
  asr('العصر', '🌤️'),
  maghrib('المغرب', '🌇'),
  isha('العشاء', '🌙');

  const Prayer(this.label, this.emoji);

  final String label;
  final String emoji;

  int get bit => 1 << index;
}

/// العمر الذي تظهر فيه «صلواتي» في الرئيسية.
const prayerTrackerMinAge = 7;

/// عدد الصلوات بعربية سليمة وهو مرفوع: صلاة واحدة، صلاتان، ٣ صلوات، ١١ صلاة.
String prayersCountText(int n) => switch (n) {
      <= 0 => 'لا صلوات',
      1 => 'صلاة واحدة',
      2 => 'صلاتان',
      <= 10 => '${displayDigits(n)} صلوات',
      _ => '${displayDigits(n)} صلاة',
    };

/// سجل الصلوات: لكل يوم قناع بخمس خانات. يُحفظ على الجهاز فقط.
class PrayerLog {
  const PrayerLog([this.days = const {}]);

  /// 'yyyy-mm-dd' ← قناع الصلوات.
  final Map<String, int> days;

  static String key(int childId) => 'prayers_$childId';

  /// لا نحتفظ بأقدم من هذا (يكفي للتقرير ولا يكبر السجل).
  static const keepDays = 120;

  static const _full = 31;

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  int maskOf(DateTime d) => days[dayKey(d)] ?? 0;

  bool done(DateTime d, Prayer p) => maskOf(d) & p.bit != 0;

  int countOn(DateTime d) {
    var m = maskOf(d), c = 0;
    while (m != 0) {
      c += m & 1;
      m >>= 1;
    }
    return c;
  }

  bool fullOn(DateTime d) => maskOf(d) == _full;

  bool get isEmpty => days.isEmpty;

  PrayerLog toggle(DateTime d, Prayer p) {
    final k = dayKey(d);
    final m = (days[k] ?? 0) ^ p.bit;
    final next = {...days};
    if (m == 0) {
      next.remove(k);
    } else {
      next[k] = m;
    }
    return PrayerLog(next);
  }

  /// آخر سبعة أيام حتى [today]، الأقدم أولًا.
  static List<DateTime> week(DateTime today) {
    final t = _date(today);
    return [for (var i = 6; i >= 0; i--) DateTime(t.year, t.month, t.day - i)];
  }

  int weekTotal(DateTime today) =>
      week(today).fold(0, (s, d) => s + countOn(d));

  String encode() => jsonEncode({'v': 1, 'd': days});

  /// يتجاهل البيانات التالفة، ويُسقط ما هو أقدم من [keepDays].
  static PrayerLog decode(String? raw, {DateTime? now}) {
    if (raw == null || raw.isEmpty) return const PrayerLog();
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return const PrayerLog();
    }
    final d = j is Map ? j['d'] : null;
    if (d is! Map) return const PrayerLog();
    final t = _date(now ?? DateTime.now());
    final oldest = DateTime(t.year, t.month, t.day - keepDays);
    final out = <String, int>{};
    final re = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
    for (final e in d.entries) {
      final k = e.key, v = e.value;
      if (k is! String || v is! int || v < 1 || v > _full) continue;
      final m = re.firstMatch(k);
      if (m == null) continue;
      final day =
          DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
      if (dayKey(day) != k || day.isBefore(oldest) || day.isAfter(t)) continue;
      out[k] = v;
    }
    return PrayerLog(out);
  }
}
