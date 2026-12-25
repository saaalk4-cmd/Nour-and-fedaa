import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/spaced_review.dart';
import 'package:buraq/domain/trial_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// في مصر تتقدّم الساعة ليلة آخر جمعة من أبريل، وتتأخر آخر ليلة خميس من أكتوبر:
/// يوم من 23 ساعة ويوم من 25. هذه الاختبارات تعمل بتوقيت القاهرة، كما في CI:
/// TZ=Africa/Cairo flutter test test/clock_change_test.dart
final _summerTime =
    DateTime(2027, 7).timeZoneOffset != DateTime(2027).timeZoneOffset;

void main() {
  final skip = _summerTime ? null : 'توقيت هذا الجهاز لا يتغيّر';
  // آخر الأسبوع الذي تتغيّر فيه الساعة، في الربيع ثم في الخريف.
  final weeks = [DateTime(2027, 5, 2, 10), DateTime(2026, 10, 31, 10)];
  List<DateTime> days(DateTime last, int n) => [
        for (var i = n - 1; i >= 0; i--)
          DateTime(last.year, last.month, last.day - i)
      ];

  test('a review is due after whole days', () {
    for (final week in weeks) {
      for (final day in days(week, 40)) {
        for (final (box, wait) in reviewIntervalsDays.indexed) {
          expect(dueDateFor(box, day),
              DateTime(day.year, day.month, day.day + wait),
              reason: '$wait أيام من $day');
        }
      }
    }
  }, skip: skip);

  test('the last days of use are all there, each once', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_test').path);
    for (final week in weeks) {
      final got = await UsageRepository().lastDays(1, 7, now: week);
      expect([for (final (d, _) in got) d], days(week, 7));
    }
    await AppDatabase.instance.close();
  }, skip: skip);

  test('the trial summary counts seven days in a week', () {
    for (final week in weeks) {
      final s = computeTrialSummary(
          level: CourseLevel.values.first,
          done: {'a': days(week, 8).first.add(const Duration(hours: 9))},
          mistakes: const {},
          usage: [for (final d in days(week, 30)) (d, 60)],
          courses: const [],
          now: week);
      expect(s.activeDays7, 7, reason: 'أيام النشاط حتى $week');
      expect(s.daysSinceStart, 29, reason: 'من أول يوم حتى $week');
    }
  }, skip: skip);
}
