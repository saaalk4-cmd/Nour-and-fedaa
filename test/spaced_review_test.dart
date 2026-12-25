import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/hifz_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/review_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/spaced_review.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('schedule', () {
    test('box rises on success up to the last, resets on forgetting', () {
      expect(nextBox(0, remembered: true), 1);
      expect(nextBox(maxReviewBox, remembered: true), maxReviewBox);
      expect(nextBox(3, remembered: false), 0);
    });

    test('intervals grow and due date counts from today', () {
      expect(reviewIntervalsDays, [1, 3, 7, 14, 30]);
      final today = DateTime(2026, 5, 10, 18, 30);
      expect(dueDateFor(0, today), DateTime(2026, 5, 11));
      expect(dueDateFor(2, today), DateTime(2026, 5, 17));
    });
  });

  test('a day asks for a few reviews, more as the child grows', () {
    final each = [for (final b in AgeBand.values) dailyReviews(b)];
    expect(each, [2, 3, 4, 5]);
  });

  group('storage', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() async {
      await databaseFactory.setDatabasesPath(
          Directory.systemTemp.createTempSync('buraq_test').path);
      await AppDatabase.instance.close();
    });

    test('completing a lesson schedules review for tomorrow, not today',
        () async {
      final day = DateTime(2026, 5, 10, 9);
      await ProgressRepository()
          .complete(childId: 1, lessonId: 'a', stars: 2, now: day);
      final r = ReviewRepository();
      expect(await r.due(1, now: day), isEmpty);
      expect(await r.due(1, now: DateTime(2026, 5, 11)), ['a']);
    });

    test('review moves the due date out; forgetting brings it back', () async {
      final r = ReviewRepository();
      final d0 = DateTime(2026, 5, 10);
      await ProgressRepository()
          .complete(childId: 1, lessonId: 'a', stars: 2, now: d0);
      final d1 = DateTime(2026, 5, 11);
      await r.recordReview(1, 'a', remembered: true, now: d1); // box 1 -> +3
      expect(await r.due(1, now: DateTime(2026, 5, 13)), isEmpty);
      expect(await r.due(1, now: DateTime(2026, 5, 14)), ['a']);
      await r.recordReview(1, 'a',
          remembered: false, now: DateTime(2026, 5, 14));
      expect(await r.due(1, now: DateTime(2026, 5, 15)), ['a']); // box 0 -> +1
    });

    test('repeating a lesson does not reset its review schedule', () async {
      final r = ReviewRepository();
      final d0 = DateTime(2026, 5, 10);
      await ProgressRepository()
          .complete(childId: 1, lessonId: 'a', stars: 2, now: d0);
      await r.recordReview(1, 'a',
          remembered: true, now: DateTime(2026, 5, 11));
      await ProgressRepository().complete(
          childId: 1, lessonId: 'a', stars: 2, now: DateTime(2026, 5, 12));
      expect(await r.due(1, now: DateTime(2026, 5, 13)), isEmpty);
    });

    group('today', () {
      final day0 = DateTime(2026, 5, 1, 9), today = DateTime(2026, 5, 20, 17);
      final r = ReviewRepository();
      Future<void> learn(List<String> ids,
          {int child = 1, DateTime? at}) async {
        for (final id in ids) {
          await ProgressRepository().complete(
              childId: child, lessonId: id, stars: 1, now: at ?? day0);
        }
      }

      Future<List<String>> left(
              {int limit = 3, DateTime? now, Set<String> skip = const {}}) =>
          r.today(1,
              limit: limit,
              now: now ?? today,
              skip: skip,
              surahOf: (l) =>
                  l.startsWith('s') ? int.parse(l.substring(1, 4)) : null);

      test('asks for a few, not for all that is due', () async {
        await learn([for (var i = 0; i < 40; i++) 'l${i + 10}']);
        expect(await r.due(1, now: today), hasLength(40));
        expect(await left(), ['l10', 'l11', 'l12']);
      });

      test('ends when they are done, however well', () async {
        await learn(['a', 'b', 'c', 'd', 'e', 'f']);
        await r.recordReview(1, 'a', remembered: true, now: today);
        expect(await left(), ['b', 'c']);
        await r.recordReview(1, 'b', remembered: false, now: today);
        expect(await left(), ['c']);
        await r.recordReview(1, 'c', remembered: true, now: today);
        expect(await left(), isEmpty);
        // والباقي في الأيام التالية، ومعه ما نسيه.
        final next = await left(now: DateTime(2026, 5, 21, 8), limit: 9);
        expect(next.toSet(), {'d', 'e', 'f', 'b'});
      });

      test('does not count a lesson learned today', () async {
        await learn(['a', 'b', 'c', 'd']);
        await learn(['new1', 'new2'], at: today);
        expect(await left(), ['a', 'b', 'c']);
      });

      test('does not count what another child did', () async {
        await learn(['a', 'b', 'c', 'd']);
        await learn(['a', 'b'], child: 2);
        await r.recordReview(2, 'a', remembered: true, now: today);
        expect(await left(), ['a', 'b', 'c']);
      });

      test('leaves no place for a paused lesson', () async {
        await learn(['a', 'b', 'c', 'd']);
        expect(await left(skip: {'a', 'c'}), ['b', 'd']);
      });

      test('brings a surah once, however many of its lessons are due',
          () async {
        await learn(['s079_1', 's079_2', 's079_3', 's080_1', 's080_2', 'x']);
        expect(await left(), ['s079_1', 's080_1', 'x']);
        // راجع درسًا منها، فلا تعود السورة إلا في يوم آخر، بدرس آخر.
        await r.recordReview(1, 's079_1', remembered: true, now: today);
        expect(await left(), ['s080_1', 'x']);
        expect(
            await left(now: DateTime(2026, 5, 21)), ['s079_2', 's080_1', 'x']);
      });

      test('takes the game of a surah for all that is due of it', () async {
        await learn(['s079_1', 's079_2', 's080_1', 'x', 'y']);
        await learn(['s079_9'], at: today);
        // درس منها أقدم في الجدول من غيره، فلكل درس موعده التالي.
        await r.recordReview(1, 's079_1',
            remembered: true, now: DateTime(2026, 5, 2));
        await r.recordDue(1, ['s079_1', 's079_2', 's079_9', 's079_5'],
            remembered: true, now: today);
        expect(await left(), ['s080_1', 'x'], reason: 'سورة واحدة من ثلاثة');
        Future<List<String>> due(int day) =>
            r.due(1, now: DateTime(2026, 5, day));
        expect(await due(20), ['s080_1', 'x', 'y']);
        expect(await due(21), contains('s079_9'), reason: 'لم يحن موعده بعد');
        expect(await due(22), isNot(contains('s079_2')));
        expect(await due(23), contains('s079_2'));
        expect(await due(26), isNot(contains('s079_1')));
        expect(await due(27), contains('s079_1'));
      });

      test('brings a forgotten surah back once, the next day', () async {
        await learn(['s079_1', 's079_2', 's080_1']);
        await r.recordDue(1, ['s079_1', 's079_2'],
            remembered: false, now: today);
        expect(await left(), ['s080_1']);
        expect(await left(now: DateTime(2026, 5, 21)), ['s080_1', 's079_1']);
      });

      test('starts with what is nearest to being forgotten', () async {
        // راجعه أمس لأول مرة فموعده اليوم، وتأخر آخر أسبوعًا عن موعد الشهر.
        await learn(['month', 'fresh', 'late']);
        for (final d in [2, 5, 12, 26]) {
          await r.recordReview(1, 'month',
              remembered: true, now: DateTime(2026, 5, d));
        }
        // الآن: month موعده 25 يونيو. fresh وlate مستحقان من 2 مايو.
        await r.recordReview(1, 'late',
            remembered: true, now: DateTime(2026, 6, 1)); // موعده 4 يونيو
        await r.recordReview(1, 'fresh',
            remembered: false, now: DateTime(2026, 6, 30)); // موعده 1 يوليو
        final now = DateTime(2026, 7, 2);
        expect(await r.due(1, now: now), ['late', 'month', 'fresh']);
        // late تأخر 28 يومًا عن ثلاثة، وfresh يومًا عن يوم، وmonth 7 عن 30.
        expect(await left(now: now), ['late', 'fresh', 'month']);
      });
    });

    test('due lists are per child and oldest first', () async {
      final r = ReviewRepository();
      final p = ProgressRepository();
      await p.complete(
          childId: 1, lessonId: 'b', stars: 1, now: DateTime(2026, 5, 2));
      await p.complete(
          childId: 1, lessonId: 'a', stars: 1, now: DateTime(2026, 5, 1));
      await p.complete(
          childId: 2, lessonId: 'c', stars: 1, now: DateTime(2026, 5, 1));
      final now = DateTime(2026, 5, 20);
      expect(await r.due(1, now: now), ['a', 'b']);
      expect(await r.due(2, now: now), ['c']);
    });

    test('a child who finished it all is asked for a few, in every place',
        () async {
      // كل دروس السور في مستواه مستحقة، ومعها درس أوقفه فريق براق.
      final id = await ChildRepository().add(ChildDraft(
          nickname: 'ن',
          avatar: 'star',
          birthYear: DateTime.now().year - 9,
          birthMonth: 1));
      final long = DateTime.now().subtract(const Duration(days: 60));
      final index = await HifzRepository().index();
      final surahLessons = [
        for (final l in index.lessons.keys)
          if (l.startsWith('n2_')) l
      ];
      expect(surahLessons.length, greaterThan(20));
      for (final l in ['x0', ...surahLessons]) {
        await ProgressRepository()
            .complete(childId: id, lessonId: l, stars: 1, now: long);
      }
      final c = ProviderContainer(overrides: [
        pausedLessonsProvider.overrideWithValue(const {'x0'})
      ]);
      addTearDown(c.dispose);
      c.read(selectedChildIdProvider.notifier).state = id;
      final due = await c.read(dueReviewProvider.future);
      expect(due, hasLength(dailyReviews(AgeBand.nashia)));
      expect(due, isNot(contains('x0')));
      final surahs = {for (final l in due) index.lessons[l]!.first};
      expect(surahs, hasLength(due.length), reason: 'لا تتكرر سورة في اليوم');
      final sky = await c.read(hifzSkyProvider(id).future);
      expect({
        for (final l in sky.lights)
          if (l.due) l.surah
      }, surahs);
    });
  });
}
