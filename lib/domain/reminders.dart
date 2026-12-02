import 'arabic_digits.dart';

/// إعدادات تذكير ولي الأمر. كلها مطفأة افتراضيًا: لا إشعار إلا بموافقته.
class ReminderSettings {
  const ReminderSettings({
    this.daily = false,
    this.hour = 17,
    this.minute = 0,
    this.weekly = false,
  });

  final bool daily;
  final int hour;
  final int minute;

  /// ملخص الجمعة.
  final bool weekly;

  /// الأوقات المتاحة: بعد المدرسة وقبل النوم، أو صباح العطلة.
  /// لا أوقات متأخرة ولا مبكرة جدًا.
  static const hourChoices = [10, 16, 17, 18, 19, 20];

  ReminderSettings copyWith({bool? daily, int? hour, bool? weekly}) =>
      ReminderSettings(
        daily: daily ?? this.daily,
        hour: hour ?? this.hour,
        minute: minute,
        weekly: weekly ?? this.weekly,
      );
}

/// ما يلزم عن كل طفل لكتابة نص التذكير.
class ChildReminderInfo {
  const ChildReminderInfo({
    required this.nickname,
    this.sessionNumber,
    this.unitTitle,
    this.doneToday = false,
    this.sessionsThisWeek = 0,
  });

  final String nickname;

  /// حصة اليوم (null = لا منهج لفئته).
  final int? sessionNumber;
  final String? unitTitle;

  /// أتمّ درسًا اليوم بالفعل.
  final bool doneToday;
  final int sessionsThisWeek;
}

class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;

  /// الوقت المحلي على جهاز ولي الأمر.
  final DateTime at;
  final String title;
  final String body;
}

/// معرّفات الإشعارات: ١٠٠–١٠٦ التذكير اليومي لسبعة أيام، ٢٠٠ ملخص الجمعة.
const dailyReminderIds = [100, 101, 102, 103, 104, 105, 106];
const weeklyReminderId = 200;
const allReminderIds = [...dailyReminderIds, weeklyReminderId];

/// يخطط تذكيرات الأيام السبعة القادمة فقط.
///
/// - التذكير اليومي يُجدول يومًا يومًا لا متكررًا، ويُعاد التخطيط كلما فُتح
///   التطبيق أو اكتمل درس. فإن لم يُفتح التطبيق أسبوعًا تتوقف التذكيرات
///   وحدها، ولا نلاحق أسرة توقفت.
/// - لا تذكير اليوم إن أتمّ كل الأطفال درسًا اليوم.
/// - الملخص الأسبوعي يوم الجمعة الساعة ١٠ صباحًا.
List<PlannedReminder> planReminders(
  ReminderSettings s,
  List<ChildReminderInfo> kids,
  DateTime now,
) {
  if (kids.isEmpty) return const [];
  final out = <PlannedReminder>[];
  if (s.daily) {
    final allDoneToday = kids.every((k) => k.doneToday);
    for (var d = 0; d < dailyReminderIds.length; d++) {
      final at = DateTime(now.year, now.month, now.day + d, s.hour, s.minute);
      if (!at.isAfter(now)) continue;
      if (d == 0 && allDoneToday) continue;
      out.add(PlannedReminder(
        id: dailyReminderIds[d],
        at: at,
        title: 'وقت براق 🌙',
        body: dailyBody(kids),
      ));
    }
  }
  if (s.weekly) {
    var at = DateTime(now.year, now.month, now.day, 10);
    while (at.weekday != DateTime.friday || !at.isAfter(now)) {
      at = DateTime(at.year, at.month, at.day + 1, 10);
    }
    out.add(PlannedReminder(
      id: weeklyReminderId,
      at: at,
      title: 'ملخص أسبوع براق',
      body: weeklyBody(kids),
    ));
  }
  return out;
}

String dailyBody(List<ChildReminderInfo> kids) {
  final parts = [
    for (final k in kids)
      k.sessionNumber == null
          ? '${k.nickname}: درس قصير ينتظره'
          : '${k.nickname}: الحصة ${toArabicDigits(k.sessionNumber!)}'
              '${k.unitTitle == null ? '' : ' • ${k.unitTitle}'}',
  ];
  return '${parts.join('، ')}. حصة اليوم دقائق قليلة.';
}

/// بلا لوم: الأسبوع الهادئ يُقابل بدعوة لطيفة، لا بعتاب.
String weeklyBody(List<ChildReminderInfo> kids) {
  final active = kids.where((k) => k.sessionsThisWeek > 0).toList();
  if (active.isEmpty) {
    return 'أسبوع جديد يبدأ، وحصة واحدة تكفي للبداية.';
  }
  final parts = [
    for (final k in active)
      '${k.nickname} أتمّ ${_sessions(k.sessionsThisWeek)}',
  ];
  return '${parts.join('، ')} هذا الأسبوع. افتح التقرير لترى ما تعلّمه.';
}

String _sessions(int n) => switch (n) {
      1 => 'حصة',
      2 => 'حصتين',
      _ when n <= 10 => '${toArabicDigits(n)} حصص',
      _ => '${toArabicDigits(n)} حصة',
    };
