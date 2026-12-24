import 'course_level.dart';
import 'course_session.dart';

/// ملخص التجربة المقفولة لطفل واحد: نفس مقاييس النجاح اللي في الخطة،
/// محسوبة على الجهاز من غير ما حاجة تطلع منه. ولي الأمر هو اللي يقرر يبعته.
class TrialSummary {
  const TrialSummary({
    required this.level,
    required this.daysSinceStart,
    required this.activeDays7,
    required this.activeDays30,
    required this.minutes7,
    required this.sessionsDone,
    required this.sessions7,
    required this.unitChecks,
    required this.unitChecksPassed,
    required this.lessonsDone,
  });

  final CourseLevel level;

  /// من أول يوم استخدم فيه التطبيق لحد النهارده (0 = النهارده أول يوم، null = لسه ما بدأش).
  final int? daysSinceStart;
  final int activeDays7;
  final int activeDays30;
  final int minutes7;

  /// حصص المنهج اللي خلّصها كلها، وكام واحدة منها خلصت في آخر 7 أيام.
  final int sessionsDone;
  final int sessions7;

  /// مراجعات آخر الوحدة (الحصة التاسعة في كل وحدة): كام واحدة خلّصها،
  /// وكام واحدة عدّاها من أول مرة بخطأ واحد أو أقل.
  final int unitChecks;
  final int unitChecksPassed;
  final int lessonsDone;

  /// رجع بعد شهر: بدأ من 28 يوم أو أكتر، ولسه بيستخدمه في آخر أسبوع.
  bool get returnedAfterMonth => (daysSinceStart ?? 0) >= 28 && activeDays7 > 0;

  /// الخطأ المسموح في مراجعة الوحدة عشان نعتبرها «نجاح من أول مرة».
  static const passMistakes = 1;

  /// النص اللي ولي الأمر بيشاركه مع فريق التجربة. أرقام إنجليزي عشان تتقري في أي مكان.
  String toText() {
    final lines = [
      'ملخص تجربة «براق»',
      'المستوى: ${level.label}',
      'أيام من أول استخدام: ${daysSinceStart ?? '-'}',
      'أيام نشاط آخر 7 أيام: $activeDays7',
      'أيام نشاط آخر 30 يومًا: $activeDays30',
      'دقائق آخر 7 أيام: $minutes7',
      'حصص مكتملة: $sessionsDone (منها $sessions7 في آخر 7 أيام)',
      'مراجعات آخر الوحدة: $unitChecksPassed من $unitChecks من أول مرة',
      'دروس مكتملة: $lessonsDone',
      'العودة بعد شهر: ${returnedAfterMonth ? 'نعم' : 'لا'}',
      '(بلا اسم الطفل ولا أي بيانات شخصية)',
    ];
    return lines.join('\n');
  }
}

/// الحساب نفسه، من غير قاعدة بيانات، عشان يتختبر بسهولة.
/// [done]: كل درس خلّصه ← وقت إتمامه. [mistakes]: أخطاء أول مرة لكل درس.
/// [usage]: ثواني الاستخدام لكل يوم من آخر 30 يوم، الأقدم أولًا.
/// [courses]: حصص كل المستويات اللي الطفل مرّ بيها لحد مستواه الحالي.
TrialSummary computeTrialSummary({
  required CourseLevel level,
  required Map<String, DateTime?> done,
  required Map<String, int?> mistakes,
  required List<(DateTime, int)> usage,
  required List<CourseSession> courses,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final weekAgo = today.subtract(const Duration(days: 6));
  bool inWeek(DateTime d) =>
      !DateTime(d.year, d.month, d.day).isBefore(weekAgo);

  final active30 = usage.where((u) => u.$2 > 0).toList();
  final active7 = active30.where((u) => inWeek(u.$1)).toList();
  final minutes7 = (active7.fold<int>(0, (sum, u) => sum + u.$2) / 60).round();

  DateTime? first;
  for (final t in [
    ...done.values.whereType<DateTime>(),
    for (final u in active30) u.$1,
  ]) {
    if (first == null || t.isBefore(first)) first = t;
  }
  final since = first == null
      ? null
      : today.difference(DateTime(first.year, first.month, first.day)).inDays;

  var sessionsDone = 0, sessions7 = 0, checks = 0, passed = 0;
  for (final s in courses) {
    if (!s.isDone(done.keys.toSet())) continue;
    sessionsDone++;
    final times = s.lessons.map((l) => done[l]).whereType<DateTime>();
    if (times.isNotEmpty &&
        inWeek(times.reduce((a, b) => a.isAfter(b) ? a : b))) {
      sessions7++;
    }
    if (s.n % 10 == 9) {
      final m = mistakes[s.lessons.last];
      if (m != null) {
        checks++;
        if (m <= TrialSummary.passMistakes) passed++;
      }
    }
  }

  return TrialSummary(
    level: level,
    daysSinceStart: since,
    activeDays7: active7.length,
    activeDays30: active30.length,
    minutes7: minutes7,
    sessionsDone: sessionsDone,
    sessions7: sessions7,
    unitChecks: checks,
    unitChecksPassed: passed,
    lessonsDone: done.length,
  );
}
