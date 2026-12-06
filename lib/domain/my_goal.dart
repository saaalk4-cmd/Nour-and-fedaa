import 'dart:convert';

import 'arabic_digits.dart';

/// أنواع «هدفي» الشهري للمراهقين.
enum GoalKind {
  /// عدد دروس يكملها هذا الشهر (يُقاس تلقائيًا).
  lessons,

  /// عدد أيام يفتح فيها براق ويتعلّم (يُقاس تلقائيًا).
  days,

  /// هدف يكتبه بنفسه، ويسجّل إنجازه يومًا بيوم.
  custom,
}

/// اقتراحات الأرقام لكل نوع.
const goalTargets = {
  GoalKind.lessons: [8, 12, 20],
  GoalKind.days: [10, 15, 20],
  GoalKind.custom: [10, 15, 20],
};

String monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

String _dayKey(DateTime d) =>
    '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

/// هدف شهر واحد. يختاره المراهق بنفسه؛ لا يفرضه التطبيق.
class MonthlyGoal {
  const MonthlyGoal({
    required this.kind,
    required this.target,
    required this.month,
    this.text,
    this.checks = const {},
  });

  final GoalKind kind;
  final int target;

  /// الشهر بصيغة YYYY-MM.
  final String month;

  /// نص الهدف الشخصي (لنوع custom فقط).
  final String? text;

  /// أيام تسجيل الإنجاز (لنوع custom).
  final Set<String> checks;

  bool isFor(DateTime now) => month == monthKey(now);

  String get title => switch (kind) {
        GoalKind.lessons => 'أكمل ${toArabicDigits(target)} درسًا هذا الشهر',
        GoalKind.days => 'أتعلّم ${toArabicDigits(target)} يومًا هذا الشهر',
        GoalKind.custom => text ?? '',
      };

  bool checkedOn(DateTime day) => checks.contains(_dayKey(day));

  /// يسجّل إنجاز اليوم (مرة واحدة في اليوم).
  MonthlyGoal checkIn(DateTime day) => MonthlyGoal(
        kind: kind,
        target: target,
        month: month,
        text: text,
        checks: {...checks, _dayKey(day)},
      );

  /// التقدّم الحالي: من الدروس المكتملة أو الأيام النشطة أو تسجيلات الطفل.
  int progress({
    required Iterable<DateTime?> completedAt,
    required Iterable<DateTime> activeDays,
  }) =>
      switch (kind) {
        GoalKind.lessons =>
          completedAt.where((d) => d != null && monthKey(d) == month).length,
        GoalKind.days => activeDays
            .where((d) => monthKey(d) == month)
            .map(_dayKey)
            .toSet()
            .length,
        GoalKind.custom => checks.length,
      };

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'target': target,
        'month': month,
        if (text != null) 'text': text,
        'checks': checks.toList()..sort(),
      };

  String encode() => jsonEncode(toJson());

  static MonthlyGoal? decode(String? raw) {
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final kind = GoalKind.values.byName(j['kind'] as String);
      final text = (j['text'] as String?)?.trim();
      if (kind == GoalKind.custom && (text == null || text.isEmpty)) {
        return null;
      }
      return MonthlyGoal(
        kind: kind,
        target: (j['target'] as num).toInt().clamp(1, 31),
        month: j['month'] as String,
        text: text,
        checks: {for (final c in (j['checks'] as List? ?? const [])) '$c'},
      );
    } catch (_) {
      return null;
    }
  }
}
