import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/repositories/badge_repository.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/badges.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/friday.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_test').path);
    await AppDatabase.instance.close();
  });

  test('adab lessons exist for toddlers with verified-source notes', () async {
    final repo = LessonRepository();
    final list = await repo.bySection('t_adab', AgeBand.buraem);
    expect(list.map((l) => l.id), [
      't_adab_after_meal',
      't_adab_food',
      't_adab_greet',
      't_adab_sleep',
      't_adab_sneeze',
    ]);
    for (final l in list) {
      expect(l.sourceType, 'sahih_sunnah');
      expect(l.sourceNote, contains('صحيح البخاري'));
      expect(l.contentVerified, isTrue); // روجعت شرعيًا 28 نوفمبر 2026
    }
    expect(await repo.bySection('t_adab', AgeBand.atfal), isEmpty);
    expect((await repo.bySection('t_listen', AgeBand.buraem)).length, 4);
  });

  test('akhlaq lessons: general educational content, no hadith attribution',
      () async {
    final list = await LessonRepository().bySection('t_akhlaq', AgeBand.buraem);
    expect(list.map((l) => l.id), [
      't_akhlaq_kind_word',
      't_akhlaq_share',
      't_akhlaq_thanks',
      't_akhlaq_tidy',
    ]);
    for (final l in list) {
      expect(l.sourceType, 'educational');
      expect(l.icon, isNotNull);
      expect(l.contentVerified, isTrue); // روجعت شرعيًا 28 نوفمبر 2026
    }
  });

  test('badges are granted once, only when earned', () async {
    final childRepo = ChildRepository();
    final id = await childRepo.add(const ChildDraft(
        nickname: 'ن', avatar: 'star', birthYear: 2022, birthMonth: 1));
    final badges = BadgeRepository();
    expect(await badges.evaluate(id), isEmpty);

    await ProgressRepository().complete(childId: id, lessonId: 'a', stars: 3);
    expect((await badges.evaluate(id)).map((b) => b.id), ['first_lesson']);
    expect(await badges.evaluate(id), isEmpty);

    for (final l in ['b', 'c']) {
      await ProgressRepository().complete(childId: id, lessonId: l, stars: 3);
    }
    await ProgressRepository().complete(childId: id, lessonId: 'd', stars: 3);
    // 12 نجمة الآن
    expect((await badges.evaluate(id)).map((b) => b.id), ['ten_stars']);
    expect(await badges.earned(id), ['first_lesson', 'ten_stars']);
  });

  test('friday star: three lessons on a Friday, not on other days', () async {
    final id = await ChildRepository().add(const ChildDraft(
        nickname: 'ن', avatar: 'star', birthYear: 2018, birthMonth: 1));
    final thursday = DateTime(2026, 12, 3, 17);
    final friday = DateTime(2026, 12, 4, 17);
    expect(FridayChallenge.isFriday(friday), isTrue);
    final badges = BadgeRepository();
    for (final l in ['a', 'b', 'c']) {
      await ProgressRepository()
          .complete(childId: id, lessonId: l, stars: 1, now: thursday);
    }
    expect(await badges.evaluate(id, now: thursday),
        isNot(contains(predicate<BadgeDef>((b) => b.id == 'friday_star'))));
    for (final l in ['d', 'e']) {
      await ProgressRepository()
          .complete(childId: id, lessonId: l, stars: 1, now: friday);
    }
    expect((await badges.evaluate(id, now: friday)).map((b) => b.id),
        isNot(contains('friday_star')));
    await ProgressRepository()
        .complete(childId: id, lessonId: 'f', stars: 1, now: friday);
    expect((await badges.evaluate(id, now: friday)).map((b) => b.id),
        contains('friday_star'));
  });

  test('course stats count finished sessions and whole units', () {
    final all = [
      for (var n = 1; n <= 4; n++)
        CourseSession(
            n: n, unit: (n + 1) ~/ 2, unitTitle: 'u', lessons: ['l$n'])
    ];
    expect(courseStats(all, {}), (sessions: 0, units: 0));
    expect(courseStats(all, {'l1'}), (sessions: 1, units: 0));
    expect(courseStats(all, {'l1', 'l2', 'l4'}), (sessions: 3, units: 1));
  });

  test('course badges: first session, first unit, half and full year',
      () async {
    final id = await ChildRepository().add(const ChildDraft(
        nickname: 'ن', avatar: 'star', birthYear: 2022, birthMonth: 1));
    final course = [
      for (var n = 1; n <= 4; n++)
        CourseSession(
            n: n, unit: (n + 1) ~/ 2, unitTitle: 'u', lessons: ['l$n'])
    ];
    final badges = BadgeRepository();
    Future<List<String>> step(String lesson) async {
      await ProgressRepository()
          .complete(childId: id, lessonId: lesson, stars: 1);
      return [for (final b in await badges.evaluate(id, course: course)) b.id];
    }

    expect(await step('l1'), ['first_lesson', 'first_session']);
    expect(await step('l2'), ['first_unit', 'half_course']);
    expect(await step('l3'), isEmpty);
    expect(await step('l4'), ['full_course']);
    // بلا منهج لا تُمنح شارات الحصص.
    final other = await ChildRepository().add(const ChildDraft(
        nickname: 'م', avatar: 'star', birthYear: 2022, birthMonth: 1));
    await ProgressRepository()
        .complete(childId: other, lessonId: 'l1', stars: 1);
    expect(
        [for (final b in await badges.evaluate(other)) b.id], ['first_lesson']);
  });
}
