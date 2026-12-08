import 'dart:convert';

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

  /// موعد متوقّع حسابيًا لرمضان 1448 (قد يتغيّر يومًا برؤية الهلال، ويعدّله الأهل).
  static final expectedStart = DateTime(2027, 2, 8);

  static const days = 30;

  /// ساعة قابلة للاستبدال في الاختبارات.
  static DateTime Function() now = DateTime.now;

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  /// رقم يوم رمضان (1–30) أو null خارجه.
  static int? dayOf(DateTime start, [DateTime? d]) {
    final diff = _date(d ?? now()).difference(_date(start)).inDays;
    return diff >= 0 && diff < days ? diff + 1 : null;
  }

  /// الأيام الباقية حتى أول رمضان (0 أو أقل = بدأ).
  static int daysUntil(DateTime start, [DateTime? d]) =>
      _date(start).difference(_date(d ?? now())).inDays;

  /// تظهر بطاقة رمضان قبله بـ30 يومًا وطوال الشهر.
  static bool showCard(DateTime start, [DateTime? d]) {
    final until = daysUntil(start, d);
    return dayOf(start, d) != null || (until > 0 && until <= 30);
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
