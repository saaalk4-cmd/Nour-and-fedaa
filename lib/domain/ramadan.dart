import 'dart:convert';

import 'hijri.dart';

/// أعمال طيبة عامة يختارها الطفل يوميًا في رمضان (بلا أحكام ولا وعود بأجر محدد).
enum RamadanDeed {
  pray('🕌', 'صلّيت'),
  quran('📖', 'قرأت أو سمعت قرآنًا'),
  help('🤝', 'ساعدت أهلي'),
  give('🎁', 'أعطيت أو تصدّقت'),
  kind('💬', 'قلت كلمة طيبة'),
  dua('🤲', 'دعوت الله');

  const RamadanDeed(this.emoji, this.label);
  final String emoji;
  final String label;
}

/// صيام تدريبي يحدده الأهل حسب سن الطفل وقدرته.
enum RamadanFast {
  none('لم أصم'),
  half('نصف يوم'),
  full('يوم كامل');

  const RamadanFast(this.label);
  final String label;
}

class Ramadan {
  Ramadan._();

  /// أول رمضان الحالي أو القادم بتقويم أم القرى (قد يتغيّر يومًا برؤية
  /// الهلال، ويعدّله الأهل). رمضان 1448 = ٨ فبراير ٢٠٢٧، ثم يتقدّم كل سنة.
  static DateTime get expectedStart => expectedStartFor(now());

  /// «موسم» رمضان يمتد حتى ٣ شوّال، فلا يقفز الموعد إلى السنة التالية
  /// قبل أن ينتهي رمضان في البلاد التي تتأخر يومًا عن أم القرى.
  static DateTime expectedStartFor(DateTime d) {
    final h = HijriDate.of(d);
    if (h == null) return _fallback;
    final y =
        h.month < 10 || (h.month == 10 && h.day <= 3) ? h.year : h.year + 1;
    return HijriDate.toGregorian(y, 9, 1) ?? _fallback;
  }

  static final _fallback = DateTime(2027, 2, 8);

  /// تعديل الأهل يُقبل إن كان قريبًا من موعد هذه السنة فقط؛ تعديل سنة
  /// ماضية لا يعلق بالسنوات التالية.
  static DateTime effectiveStart(DateTime? saved, [DateTime? d]) {
    final e = expectedStartFor(d ?? now());
    if (saved == null) return e;
    final s = DateTime(saved.year, saved.month, saved.day);
    return s.difference(e).inDays.abs() <= 2 ? s : e;
  }

  /// أقصى عدد لأيام الشهر.
  static const days = 30;

  /// عدد أيام رمضان هذا (29 أو 30): من أوله حتى أول شوّال بتقويم أم القرى
  /// مع تعديل الأهل للتاريخ الهجري، فلا يُعدّ يوم العيد «اليوم 30 من رمضان».
  static int lengthFor(DateTime start, {int offset = 0}) {
    final h = HijriDate.of(start.add(const Duration(days: 14)));
    final eid = h == null ? null : HijriDate.toGregorian(h.year, 10, 1);
    if (eid == null) return days;
    final local = DateTime(eid.year, eid.month, eid.day - offset);
    return local.difference(_date(start)).inDays.clamp(29, days);
  }

  /// ساعة قابلة للاستبدال في الاختبارات.
  static DateTime Function() now = DateTime.now;

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  /// رقم يوم رمضان (1–[length]) أو null خارجه.
  static int? dayOf(DateTime start, [DateTime? d, int length = days]) {
    final diff = _date(d ?? now()).difference(_date(start)).inDays;
    return diff >= 0 && diff < length ? diff + 1 : null;
  }

  /// الأيام الباقية حتى أول رمضان (0 أو أقل = بدأ).
  static int daysUntil(DateTime start, [DateTime? d]) =>
      _date(start).difference(_date(d ?? now())).inDays;

  /// تظهر بطاقة رمضان قبله بـ30 يومًا وطوال الشهر.
  static bool showCard(DateTime start, [DateTime? d, int length = days]) {
    final until = daysUntil(start, d);
    return dayOf(start, d, length) != null || (until > 0 && until <= 30);
  }
}

/// سجل رمضان لطفل واحد: أعماله في كل يوم وصيامه.
class RamadanLog {
  RamadanLog({Map<int, Set<RamadanDeed>>? deeds, Map<int, RamadanFast>? fasts})
      : deeds = deeds ?? {},
        fasts = fasts ?? {};

  final Map<int, Set<RamadanDeed>> deeds;
  final Map<int, RamadanFast> fasts;

  Set<RamadanDeed> on(int day) => deeds[day] ?? const {};

  RamadanLog toggle(int day, RamadanDeed d) {
    final s = {...on(day)};
    s.contains(d) ? s.remove(d) : s.add(d);
    return RamadanLog(deeds: {...deeds, day: s}, fasts: fasts);
  }

  RamadanLog setFast(int day, RamadanFast f) =>
      RamadanLog(deeds: deeds, fasts: {...fasts, day: f});

  /// تحدّي الفوانيس: الشهر 3 عشرات، وكل فانوس بينوّر لما الطفل يعمل خير
  /// في [lanternDays] أيام أو أكتر من عشرته. [ten] من 0 لـ 2.
  static const lanternDays = 7;

  int activeDaysIn(int ten) => [
        for (var d = ten * 10 + 1; d <= ten * 10 + 10; d++)
          if (on(d).isNotEmpty) d
      ].length;

  bool lanternLit(int ten) => activeDaysIn(ten) >= lanternDays;

  int get totalDeeds => deeds.values.fold(0, (a, s) => a + s.length);

  int get fastDays => fasts.values.where((f) => f != RamadanFast.none).length;

  String toJson() => jsonEncode({
        'deeds': {
          for (final e in deeds.entries)
            if (e.value.isNotEmpty)
              '${e.key}': [for (final d in e.value) d.name],
        },
        'fasts': {for (final e in fasts.entries) '${e.key}': e.value.name},
      });

  factory RamadanLog.fromJson(String? s) {
    if (s == null || s.isEmpty) return RamadanLog();
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      final deeds = <int, Set<RamadanDeed>>{};
      (j['deeds'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
        deeds[int.parse(k)] = {
          for (final n in v as List<dynamic>)
            for (final d in RamadanDeed.values)
              if (d.name == n) d,
        };
      });
      final fasts = <int, RamadanFast>{};
      (j['fasts'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
        for (final f in RamadanFast.values) {
          if (f.name == v) fasts[int.parse(k)] = f;
        }
      });
      return RamadanLog(deeds: deeds, fasts: fasts);
    } catch (_) {
      return RamadanLog();
    }
  }
}
