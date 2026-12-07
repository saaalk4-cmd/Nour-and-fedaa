import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/data/sync/sync_service.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _freshDevice() async {
  await AppDatabase.instance.close();
  await databaseFactory
      .setDatabasesPath(Directory.systemTemp.createTempSync('buraq_lvl').path);
}

Child _kid(int birthYear, {CourseLevel? level, AgeBand? band}) => Child(
    id: 1,
    nickname: 'a',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1,
    bandOverride: band,
    courseLevel: level);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(_freshDevice);
  final now = DateTime(2026, 12, 7);

  test('eight levels in order from little sprouts to teens 2', () {
    expect(CourseLevel.values.map((l) => l.key), [
      'buraem_small',
      'buraem',
      'atfal',
      'atfal2',
      'nashia',
      'nashia2',
      'murahiqun',
      'murahiqun2',
    ]);
    expect(CourseLevel.atfal.next, CourseLevel.atfal2);
    expect(CourseLevel.atfal2.next, CourseLevel.nashia);
    expect(CourseLevel.murahiqun2.next, isNull);
    expect(CourseLevel.startFor(AgeBand.atfal, 7), CourseLevel.atfal);
    expect(CourseLevel.startFor(AgeBand.buraem, 2), CourseLevel.buraemSmall);
  });

  test('a child starts at the first level of their band', () {
    expect(_kid(2020).course(now: now), CourseLevel.atfal); // 6 سنين
    expect(_kid(2016).course(now: now), CourseLevel.nashia); // 10 سنين
    expect(_kid(2024).course(now: now), CourseLevel.buraemSmall);
  });

  test('finishing a level moves the child on without waiting for a birthday',
      () {
    final c = _kid(2020, level: CourseLevel.nashia); // 6 سنين خلّص أطفال 2
    expect(c.course(now: now), CourseLevel.nashia);
    expect(c.band(now: now), AgeBand.nashia);
  });

  test('growing older never keeps a child on a lower level', () {
    final c = _kid(2014, level: CourseLevel.atfal2); // 12 سنة
    expect(c.course(now: now), CourseLevel.murahiqun);
    expect(c.band(now: now), AgeBand.murahiqun);
  });

  test('the level is saved, and choosing a band by hand resets it', () async {
    final repo = ChildRepository();
    final id = await repo.add(const ChildDraft(
        nickname: 'ن', avatar: 'star', birthYear: 2020, birthMonth: 1));
    await repo.setCourseLevel(id, CourseLevel.atfal2);
    expect((await repo.byId(id))!.courseLevel, CourseLevel.atfal2);
    await repo.setBand(id, AgeBand.atfal);
    expect((await repo.byId(id))!.courseLevel, isNull);
  });

  test('the curriculum follows the level', () async {
    final a = await SessionRepository().forLevel(CourseLevel.atfal);
    final c = _kid(2020, level: CourseLevel.nashia);
    final n = await SessionRepository().forChild(c, now: now);
    expect(a, isNotEmpty);
    expect(n.first.lessons,
        (await SessionRepository().forLevel(CourseLevel.nashia)).first.lessons);
  });

  test('the level moves to a new device and never goes back on merge',
      () async {
    final store = MemoryCloudStore();
    final repo = ChildRepository();
    final id = await repo.add(const ChildDraft(
        nickname: 'م', avatar: 'star', birthYear: 2020, birthMonth: 1));
    await repo.setCourseLevel(id, CourseLevel.nashia);
    final sync = SyncService(uid: 'u1', store: store);
    await sync.pushChild(id);

    await _freshDevice();
    await sync.pull();
    final c = (await repo.all()).single;
    expect(c.courseLevel, CourseLevel.nashia);

    // جهاز متأخر بمستوى أقل ما ينزّلش الطفل
    await repo.setCourseLevel(c.id, CourseLevel.nashia2);
    await sync.pull();
    expect((await repo.all()).single.courseLevel, CourseLevel.nashia2);
  });

  test('a v6 database gains the level column', () async {
    final dir = Directory.systemTemp.createTempSync('buraq_mig7').path;
    await databaseFactory.setDatabasesPath(dir);
    await AppDatabase.instance.close();
    final old = await databaseFactory.openDatabase(p.join(dir, 'buraq.db'),
        options: OpenDatabaseOptions(
          version: 6,
          onCreate: (db, _) async {
            await db.execute('''CREATE TABLE children(
              id INTEGER PRIMARY KEY AUTOINCREMENT, nickname TEXT NOT NULL,
              avatar TEXT NOT NULL DEFAULT 'star', birth_year INTEGER NOT NULL,
              birth_month INTEGER NOT NULL, band_override TEXT, cloud_id TEXT,
              stars INTEGER NOT NULL DEFAULT 0, points INTEGER NOT NULL DEFAULT 0)''');
            await db.insert('children',
                {'nickname': 'قديم', 'birth_year': 2019, 'birth_month': 1});
          },
        ));
    await old.close();
    final repo = ChildRepository();
    final c = (await repo.all()).single;
    expect(c.courseLevel, isNull);
    await repo.setCourseLevel(c.id, CourseLevel.atfal2);
    expect((await repo.byId(c.id))!.courseLevel, CourseLevel.atfal2);
  });

  test('finishing every session of a level offers the next one', () async {
    final repo = ChildRepository();
    final y = DateTime.now().year - 2;
    final id = await repo.add(
        ChildDraft(nickname: 'ص', avatar: 'star', birthYear: y, birthMonth: 1));
    final box = ProviderContainer();
    addTearDown(box.dispose);
    box.read(selectedChildIdProvider.notifier).state = id;
    expect(await box.read(levelUpProvider.future), isNull);

    final all = await SessionRepository().forLevel(CourseLevel.buraemSmall);
    for (final s in all) {
      for (final l in s.lessons) {
        await ProgressRepository().complete(childId: id, lessonId: l, stars: 3);
      }
    }
    box.invalidate(levelUpProvider);
    final report = await box.read(childReportProvider(id).future);
    expect(report.levelsDone, [CourseLevel.buraemSmall]);
    final up = await box.read(levelUpProvider.future);
    expect(up?.from, CourseLevel.buraemSmall);
    expect(up?.to, CourseLevel.buraem);

    await repo.setCourseLevel(id, CourseLevel.buraem);
    box.invalidate(selectedChildProvider);
    expect(await box.read(levelUpProvider.future), isNull);
  });

  test('finishing kids 1 offers kids 2', () async {
    final repo = ChildRepository();
    final id = await repo.add(const ChildDraft(
        nickname: 'ط', avatar: 'star', birthYear: 2020, birthMonth: 1));
    final all = await SessionRepository().forLevel(CourseLevel.atfal);
    for (final s in all) {
      for (final l in s.lessons) {
        await ProgressRepository().complete(childId: id, lessonId: l, stars: 3);
      }
    }
    final box = ProviderContainer();
    addTearDown(box.dispose);
    box.read(selectedChildIdProvider.notifier).state = id;
    final up = await box.read(levelUpProvider.future);
    expect(up?.from, CourseLevel.atfal);
    expect(up?.to, CourseLevel.atfal2);
  });

  test('no move is offered while the next level is not written yet', () async {
    final repo = ChildRepository();
    final id = await repo.add(const ChildDraft(
        nickname: 'ن', avatar: 'star', birthYear: 2017, birthMonth: 1));
    final all = await SessionRepository().forLevel(CourseLevel.nashia);
    for (final s in all) {
      for (final l in s.lessons) {
        await ProgressRepository().complete(childId: id, lessonId: l, stars: 3);
      }
    }
    final box = ProviderContainer();
    addTearDown(box.dispose);
    box.read(selectedChildIdProvider.notifier).state = id;
    final next = await SessionRepository().forLevel(CourseLevel.nashia2);
    expect(await box.read(levelUpProvider.future),
        next.isEmpty ? isNull : isNotNull);
  });
}
