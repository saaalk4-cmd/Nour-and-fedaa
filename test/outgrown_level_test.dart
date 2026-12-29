import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/features/home/kids_home.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/large_text.dart';
import 'helpers/whole_app.dart';

/// طفل أتمّ 8 سنوات هذا الشهر، وكان قد أتمّ أول [sessions] حصص من «أطفال 2».
Future<void> _justEight(int sessions) async {
  final now = DateTime.now();
  final db = await AppDatabase.instance.database;
  await db.update(
      'children',
      {
        'birth_year': now.year - 8,
        'birth_month': now.month,
        'course_level': CourseLevel.atfal2.key,
      },
      where: 'id = ?',
      whereArgs: [child]);
  final all =
      await app.read(sessionRepositoryProvider).forLevel(CourseLevel.atfal2);
  for (final s in all.take(sessions)) {
    for (final l in s.lessons) {
      await app
          .read(progressRepositoryProvider)
          .complete(childId: child, lessonId: l, stars: 3);
    }
  }
}

void main() {
  useWholeApp();
  setUpAll(loadAppFont);
  final noon = DateTime(2026, 12, 6, 12);

  testWidgets(
      'a child outgrew an unfinished level: the parent hears of it, and may '
      'let them finish it first', (t) async {
    await openApp(t, 8, noon,
        path: '/parent/dashboard',
        shows: key('parents_corner_tile'),
        first: () => _justEight(2));
    final note = key('outgrown_$child');
    for (final said in [
      'أتمّ طفلك 8 سنوات',
      '«ناشئة 1»',
      '2 من 70 حصة في «أطفال 2»',
    ]) {
      expect(find.descendant(of: note, matching: find.textContaining(said)),
          findsOneWidget,
          reason: said);
    }

    await t.tap(key('finish_outgrown_$child'));
    await settle(t);
    expect(note, findsNothing);
    final kid =
        await t.runAsync(() => app.read(childRepositoryProvider).byId(child));
    expect(kid!.course(), CourseLevel.atfal2);

    await goTo(t, '/home');
    expect(find.byType(KidsHome), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('nothing is said when no session of it was done', (t) async {
    await openApp(t, 8, noon,
        path: '/parent/dashboard',
        shows: key('parents_corner_tile'),
        first: () => _justEight(0));
    expect(key('outgrown_$child'), findsNothing);
    await closeApp(t);
  });

  testWidgets('it reads well in the largest text', (t) async {
    await readsWell(t, 8, (look) async {
      await goTo(t, '/parent/dashboard');
      await sees(t, key('outgrown_$child'));
      await look('ما كبر عنه الطفل');
    }, first: () => _justEight(34));
  });
}
