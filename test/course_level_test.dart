import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/data/sync/sync_service.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/features/home/level_up_card.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/app_font.dart';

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

  test('a level the child outgrew is remembered for two months', () {
    CourseLevel? outgrown(DateTime now,
            {int month = 5, AgeBand? band, CourseLevel? level}) =>
        Child(
                id: 1,
                nickname: 'ن',
                avatar: 'star',
                birthYear: 2018,
                birthMonth: month,
                bandOverride: band,
                courseLevel: level)
            .outgrown(now: now);
    const two = CourseLevel.atfal2;
    expect(outgrown(DateTime(2026, 4, 30), level: two), isNull); // 7 سنوات
    expect(outgrown(DateTime(2026, 5, 1), level: two), two);
    expect(outgrown(DateTime(2026, 6, 30), level: two), two);
    expect(outgrown(DateTime(2026, 7, 1), level: two), isNull);
    expect(outgrown(DateTime(2027, 1, 20), month: 12), CourseLevel.atfal);
    // في الثالثة يتغيّر المستوى، والفئة واحدة.
    expect(outgrown(DateTime(2021, 5, 1)), CourseLevel.buraemSmall);
    expect(outgrown(DateTime(2022, 5, 1)), isNull);
    // اختار ولي الأمر فئته بنفسه، أو سبق الطفل سنه إليها.
    final may = DateTime(2026, 5, 2);
    expect(outgrown(may, band: AgeBand.nashia), isNull);
    expect(outgrown(may, level: CourseLevel.nashia), isNull);
  });

  test('the parent may let a child finish any level before moving on', () {
    for (final (level, age) in [
      (CourseLevel.buraemSmall, 3),
      (CourseLevel.buraem, 5),
      (CourseLevel.atfal, 8),
      (CourseLevel.atfal2, 8),
      (CourseLevel.nashia, 12),
      (CourseLevel.nashia2, 12),
    ]) {
      final grown = _kid(now.year - age, level: level);
      expect(grown.course(now: now), isNot(level));
      final kept = _kid(now.year - age, level: level, band: level.band);
      expect(kept.course(now: now), level);
      expect(kept.outgrown(now: now), isNull);
    }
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
    await sync.pushChild(id, chosen: true);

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
    expect(report.levelsDone.map((l) => l.$1), [CourseLevel.buraemSmall]);
    final up = await box.read(levelUpProvider.future);
    expect(up?.from, CourseLevel.buraemSmall);
    expect(up?.to, CourseLevel.buraem);

    await repo.setCourseLevel(id, CourseLevel.buraem);
    box.invalidate(selectedChildProvider);
    expect(await box.read(levelUpProvider.future), isNull);
  });

  test('the last level ends the course, and no other level does', () async {
    final repo = ChildRepository();
    final id = await repo.add(ChildDraft(
        nickname: 'م',
        avatar: 'star',
        birthYear: DateTime.now().year - 13,
        birthMonth: 1));
    final box = ProviderContainer();
    addTearDown(box.dispose);
    box.read(selectedChildIdProvider.notifier).state = id;
    Future<bool> over() {
      box.invalidate(selectedChildProvider);
      return box.read(courseDoneProvider.future);
    }

    for (final level in [CourseLevel.murahiqun, CourseLevel.murahiqun2]) {
      await repo.setCourseLevel(id, level);
      expect(await over(), isFalse, reason: 'لم يبدأ ${level.label}');
      final all = await SessionRepository().forLevel(level);
      for (final s in all) {
        for (final l in s.lessons) {
          if (l == all.last.lessons.last) {
            expect(await over(), isFalse, reason: 'بقي درس');
          }
          await ProgressRepository()
              .complete(childId: id, lessonId: l, stars: 3);
        }
      }
      expect(await over(), level == CourseLevel.murahiqun2);
      expect(await box.read(levelUpProvider.future),
          level == CourseLevel.murahiqun2 ? isNull : isNotNull);
    }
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

  group('the finished level card', () {
    setUpAll(loadAppFont);
    // بالخط المعتاد في سطر واحد، وبأكبر خط لا تنكسر فيه كلمة ولا «(2–3)».
    for (final (width, font) in [
      (320.0, 1.0),
      (360.0, 1.0),
      (320.0, 2.0),
      (360.0, 2.0)
    ]) {
      testWidgets('keeps the name of the level whole at $width ×$font',
          (t) async {
        t.view.physicalSize = Size(width, 700);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        for (final from in CourseLevel.values) {
          final to = from.next;
          if (to == null) continue;
          await t.pumpWidget(ProviderScope(
            key: UniqueKey(),
            overrides: [
              levelUpProvider.overrideWith((_) async => (
                    child: const Child(
                        id: 1,
                        nickname: 'ن',
                        avatar: 'star',
                        birthYear: 2020,
                        birthMonth: 1),
                    from: from,
                    to: to
                  )),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              builder: (c, page) => MediaQuery(
                data: MediaQuery.of(c).copyWith(
                    textScaler: AppTextScaler(TextScaler.linear(font))),
                child: page!,
              ),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: Padding(
                      padding: EdgeInsets.all(18), child: LevelUpCard()),
                ),
              ),
            ),
          ));
          await t.pump();
          await t.pump(const Duration(seconds: 1));
          for (final (key, label) in [
            ('level_up_title', from.label),
            ('level_up_next', to.label)
          ]) {
            final p = t.renderObject<RenderParagraph>(find.descendant(
                of: find.byKey(Key(key)), matching: find.byType(RichText)));
            for (final part in font == 1 ? [label] : label.split(' ')) {
              final at = p.text.toPlainText().indexOf(part);
              expect(at, greaterThan(0), reason: part);
              final lines = {
                for (final b in p.getBoxesForSelection(TextSelection(
                    baseOffset: at, extentOffset: at + part.length)))
                  b.top.round()
              };
              expect(lines, hasLength(1), reason: '$part في «$label»');
            }
          }
        }
        expect(t.takeException(), isNull);
      });
    }
  });
}
