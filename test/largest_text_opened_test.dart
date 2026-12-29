import 'package:buraq/domain/course_level.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/large_text.dart';
import 'helpers/months_of_use.dart';
import 'helpers/opened.dart';
import 'helpers/whole_app.dart';

/// ما لا يظهر أول ما تُفتح الشاشة: خطوات الدرس كلها قبل حلّها وبعده، والنوافذ التي
/// يفتحها زر. بأكبر خط في الهاتف، كل كلمة فيها كاملة.
void main() {
  useWholeApp();

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age every step of a lesson reads well to its stars',
        (t) async {
      await readsWell(t, age, (look) => itsLessons(t, age, look));
    });
  }

  for (final age in [5, 8, 12]) {
    testWidgets('a child who has grown to $age reads it well', (t) async {
      await readsWell(t, age, (look) => grownUp(t, look),
          first: () => wasYounger(age));
    });
  }

  for (final (age, level) in const [
    (6, CourseLevel.atfal2),
    (9, CourseLevel.nashia2),
    (13, CourseLevel.murahiqun2),
  ]) {
    testWidgets('at age $age Ramadan reads well', (t) async {
      await readsWell(t, age, (look) => inRamadan(t, look),
          first: () => monthsOfUse(level), day: fridayInRamadan);
    });
  }

  testWidgets('the end of a story reads well', (t) async {
    await readsWell(t, 9, (look) => endOfAStory(t, look));
  });

  testWidgets('what a child picks in the garden reads well', (t) async {
    await readsWell(t, 9, (look) => pickedInTheGarden(t, look),
        first: () => monthsOfUse(CourseLevel.nashia2));
  });

  testWidgets('every window a parent opens reads well', (t) async {
    await readsWell(t, 9, (look) => parentsWindows(t, look),
        first: () => monthsOfUse(CourseLevel.nashia2));
  });

  testWidgets('every window a child opens reads well', (t) async {
    await readsWell(t, 13, (look) => childsWindows(t, look));
  });
}
