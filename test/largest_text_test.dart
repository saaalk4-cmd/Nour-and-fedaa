import 'package:buraq/domain/course_level.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/every_screen.dart';
import 'helpers/large_text.dart';
import 'helpers/months_of_use.dart';
import 'helpers/whole_app.dart';

/// من اختار أكبر خط في هاتفه (ضعف المعتاد) يقرأ كل كلمة كاملة، ويصل إلى كل زر،
/// ولا يجد كلمة أصغر مما كانت.
void main() {
  useWholeApp();

  Future<void> check(
          WidgetTester t, int age, List<String> Function(int child) screens,
          {Future<void> Function()? first}) =>
      readsWell(t, age, (look) async {
        for (final path in screens(child)) {
          await goTo(t, path);
          await look(path);
        }
      }, first: first);

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age every word is whole in the largest text',
        (t) => check(t, age, (_) => screensForAge(age)));
  }

  testWidgets('every word is whole in the largest text on the other screens',
      (t) => check(t, 9, screensForAll));

  for (final (age, level) in [
    (6, CourseLevel.atfal),
    (9, CourseLevel.nashia2),
    (13, CourseLevel.murahiqun2),
  ]) {
    testWidgets('after months of use at age $age every word is whole too',
        (t) async {
      await check(
          t,
          age,
          (child) => [
                '/home',
                '/achievements',
                '/course',
                '/session/1',
                '/session/70',
                '/hifz',
                '/garden',
                '/stories',
                '/review',
                if (age > 6) '/prayers',
                if (age > 11) ...['/goal', '/tadabbur', '/ask'],
                '/parent/dashboard',
                '/parent/report/$child',
                '/parent/hifz/$child',
                '/parent/questions/$child',
              ],
          first: () => monthsOfUse(level));
    });
  }
}
