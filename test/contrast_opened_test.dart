import 'package:buraq/domain/course_level.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';
import 'helpers/months_of_use.dart';
import 'helpers/opened.dart';
import 'helpers/whole_app.dart';

/// ما لا يظهر أول ما تُفتح الشاشة: خطوات الدرس كلها قبل حلّها وبعده، والنوافذ التي
/// يفتحها زر. كل كلمة فيها وكل أيقونة تُرى على ما خلفها.
void main() {
  useWholeApp();
  setUpAll(loadIconFont);

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age every step of a lesson is clear to its stars',
        (t) async {
      await staysClear(t, age, 10, (look) => itsLessons(t, age, look));
    });
  }

  for (final age in [5, 8, 12]) {
    testWidgets('what a child who has grown to $age sees is clear', (t) async {
      await staysClear(t, age, 10, (look) => grownUp(t, look),
          first: () => wasYounger(age));
    });
  }

  // بطاقته في الرئيسية على سماء كل وقت.
  for (final (age, hour, level) in const [
    (6, 10, CourseLevel.atfal2),
    (9, 18, CourseLevel.nashia2),
    (13, 21, CourseLevel.murahiqun2),
  ]) {
    testWidgets('at age $age Ramadan is clear', (t) async {
      await staysClear(t, age, hour, (look) => inRamadan(t, look),
          first: () => monthsOfUse(level), day: fridayInRamadan);
    });
  }

  testWidgets('the end of a story is clear', (t) async {
    await staysClear(t, 9, 10, (look) => endOfAStory(t, look));
  });

  testWidgets('what a child picks in the garden is clear', (t) async {
    await staysClear(t, 9, 10, (look) => pickedInTheGarden(t, look),
        first: () => monthsOfUse(CourseLevel.nashia2));
  });

  testWidgets('every window a parent opens is clear', (t) async {
    await staysClear(t, 9, 10, (look) => parentsWindows(t, look),
        first: () => monthsOfUse(CourseLevel.nashia2));
  });

  testWidgets('every window a child opens is clear', (t) async {
    await staysClear(t, 13, 10, (look) => childsWindows(t, look));
  });
}
