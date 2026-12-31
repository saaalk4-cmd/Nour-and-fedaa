import 'package:buraq/domain/course_level.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';
import 'helpers/every_screen.dart';
import 'helpers/months_of_use.dart';
import 'helpers/whole_app.dart';

/// كل كلمة وكل أيقونة تُرى على ما خلفها، في كل شاشة وكل وقت من اليوم.
void main() {
  useWholeApp();
  setUpAll(loadIconFont);

  /// يفتح [screens] في كل ساعة من [hours].
  Future<void> check(WidgetTester t, int age, List<int> hours,
          List<String> Function(int child) screens,
          {Future<void> Function()? first}) =>
      staysClear(t, age, hours.first, first: first, (look) async {
        for (final hour in hours) {
          setClocks(DateTime(2026, 12, 6, hour));
          await goTo(t, '/who');
          for (final path in screens(child)) {
            await goTo(t, path);
            await look('الساعة $hour، $path');
          }
        }
      });

  const levels = {
    3: CourseLevel.buraem,
    6: CourseLevel.atfal,
    9: CourseLevel.nashia,
    13: CourseLevel.murahiqun,
  };

  // الشاشات التي سماؤها سماء الساعة. أصعبها على الكلام الداكن سماء الظهر، وعلى
  // الفاتح سماء المغرب.
  for (final MapEntry(key: age, value: level) in levels.entries) {
    testWidgets('at age $age every word is clear under the noon and sunset sky',
        (t) async {
      await check(t, age, [14, 17],
          (_) => ['/home', '/achievements', if (age > 5) '/balloons'],
          first: () => monthsOfUse(level));
    });

    testWidgets('at age $age every word is clear on its own screens',
        (t) async {
      await check(
          t,
          age,
          [21],
          (_) => [
                for (final path in screensForAge(age))
                  if (!path.startsWith('/lesson/')) path
              ],
          first: () => monthsOfUse(level));
    });
  }

  testWidgets('every word is clear on the other screens', (t) async {
    await check(
        t,
        9,
        [10],
        (child) => [
              for (final path in screensForAll(child))
                if (!path.startsWith('/parent')) path,
              '/session/51', // أرضها «صحراء النجوم»: سماؤها ليل
            ],
        first: () => monthsOfUse(CourseLevel.nashia));
  });

  testWidgets('every word is clear on the parents\' screens', (t) async {
    await check(
        t,
        9,
        [10],
        (child) => [
              for (final path in screensForAll(child))
                if (path.startsWith('/parent')) path
            ],
        first: () => monthsOfUse(CourseLevel.nashia));
  });

  // نجوم لم ينلها بعد، وشارات وأماكن مقفلة.
  testWidgets('every word is clear to a child who has just begun', (t) async {
    await check(
        t,
        13,
        [17],
        (child) => [
              '/home',
              '/session/1',
              '/course',
              '/achievements',
              '/garden',
              '/trace',
              '/trace/0',
              '/memory',
              '/words',
              '/sentences',
              '/word-search',
              '/balloons',
              '/qaida',
              '/coloring',
              '/goal',
              '/prayers',
              '/ramadan',
              '/occasion/eid_fitr',
              '/recite/112',
              '/section/arabic',
              '/parent/report/$child',
              '/parent/hifz/$child',
            ]);
  });
}
