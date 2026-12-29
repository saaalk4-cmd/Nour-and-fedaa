import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/content_pause_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/data/sync/sync_service.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/content_pause.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _OfflineStore extends MemoryCloudStore {
  @override
  Future<Map<String, dynamic>?> contentFlags() async =>
      throw Exception('offline');
}

ProviderContainer _with(ContentPause p, [List<Override> more = const []]) {
  final c = ProviderContainer(overrides: [
    contentPauseProvider.overrideWith((_) async => p),
    ...more,
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_pause').path);
    await AppDatabase.instance.close();
  });

  test('a badly written flags document never breaks the app', () {
    final p = ContentPause.fromJson({
      'lessons_off': [' a ', 'b', 3, null, ''],
      'stories_off': 'not a list',
    });
    expect(p.lessons, {'a', 'b'});
    expect(p.stories, isEmpty);
    expect(p.sections, isEmpty);
    expect(p.occasions, isEmpty);
    expect(ContentPause.fromJson(null).isEmpty, isTrue);
    final o = ContentPause.fromJson({
      'occasions_off': ['ashura']
    });
    expect(o.occasions, {'ashura'});
    expect(o.isEmpty, isFalse);
    expect(ContentPause.fromJson(o.toJson()).key, o.key);
    expect(
        ContentPause.fromJson({
          'lessons_off': ['b', 'a']
        }).key,
        p.key);
  });

  test('a paused lesson leaves its session; a fully paused one counts done',
      () {
    const s = CourseSession(n: 1, unit: 1, unitTitle: 'و', lessons: ['x', 'y']);
    expect(identical(s.without(const {'z'}), s), isTrue);
    expect(s.without(const {'x'}).lessons, ['y']);
    final empty = s.without(const {'x', 'y'});
    expect(empty.n, 1);
    expect(empty.isDone(const {}), isTrue);
  });

  test('the course skips paused lessons, so no child is stuck on one',
      () async {
    final plain = await SessionRepository().forLevel(CourseLevel.atfal);
    final first = plain.first.lessons;
    final paused =
        await SessionRepository(paused: {...first}).forLevel(CourseLevel.atfal);
    expect(paused.length, plain.length, reason: 'numbering stays the same');
    expect(paused.first.lessons, isEmpty);
    expect(pickTodaySession(paused, const {})!.n, 2);
  });

  test('the last flags reach the phone and stay there when offline', () async {
    final repo = ContentPauseRepository(SettingsRepository());
    expect((await repo.cached()).isEmpty, isTrue);
    final store = MemoryCloudStore()
      ..flags = {
        'lessons_off': ['q_ikhlas'],
        'sections_off': ['arabic'],
      };
    await repo.refresh(store);
    expect((await repo.cached()).lessons, {'q_ikhlas'});
    await expectLater(repo.refresh(_OfflineStore()), throwsException);
    expect((await repo.cached()).sections, {'arabic'});
    // حذف الوثيقة يعيد كل شيء.
    await repo.refresh(MemoryCloudStore());
    expect((await repo.cached()).isEmpty, isTrue);
  });

  test('opening home picks up new flags from the cloud', () async {
    final store = MemoryCloudStore()
      ..flags = {
        'stories_off': ['s_yunus'],
      };
    final c = ProviderContainer(overrides: [
      syncServiceProvider
          .overrideWithValue(SyncService(uid: 'u1', store: store)),
    ]);
    addTearDown(c.dispose);
    c.listen(pausedStoriesProvider, (_, __) {});
    expect((await c.read(contentPauseProvider.future)).isEmpty, isTrue);
    await c.read(contentPauseBootProvider.future);
    expect((await c.read(contentPauseProvider.future)).stories, {'s_yunus'});
    expect(c.read(pausedStoriesProvider), {'s_yunus'});
  });

  test('paused lessons and stories leave every list', () async {
    final all = await _with(ContentPause.none).read(
        sectionLessonsProvider((section: 'adhkar', band: AgeBand.atfal))
            .future);
    expect(all, isNotEmpty);
    final gone = all.first.id;
    final c = _with(ContentPause(lessons: {gone}, stories: const {'s_yunus'}));
    c.listen(pausedLessonsProvider, (_, __) {});
    await c.read(contentPauseProvider.future);
    final left = await c.read(
        sectionLessonsProvider((section: 'adhkar', band: AgeBand.atfal))
            .future);
    expect(left.map((l) => l.id), isNot(contains(gone)));
    expect(left.length, all.length - 1);
    final stories = await c.read(storiesProvider(AgeBand.atfal).future);
    expect(stories.map((s) => s.id), isNot(contains('s_yunus')));
    expect(stories, isNotEmpty);
  });

  test('a section paused by the team hides even if the parent left it on',
      () async {
    final c = _with(const ContentPause(sections: {'arabic'}), [
      sectionStatesProvider
          .overrideWith((_) async => {'arabic': true, 'quran': true}),
    ]);
    c.listen(pausedSectionsProvider, (_, __) {});
    await c.read(contentPauseProvider.future);
    expect(await c.read(activeSectionStatesProvider.future),
        {'arabic': false, 'quran': true});
  });

  testWidgets('a paused lesson shows a calm note instead of its content',
      (t) async {
    final l = Lesson.fromJson({
      'id': 'r',
      'title': 'درس',
      'band': 'atfal',
      'section': 'akhlaq',
      'source_type': 'educational',
      'steps': [
        {'type': 'reward', 'stars': 3},
      ],
    });
    await t.pumpWidget(ProviderScope(
      overrides: [
        contentPauseProvider
            .overrideWith((_) async => const ContentPause(lessons: {'r'})),
        lessonProvider('r').overrideWith((_) async => l),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: LessonScreen(lessonId: 'r')),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('content_paused')), findsOneWidget);
    expect(find.text('نراجع هذا الدرس الآن'), findsOneWidget);
    expect(find.text('درس'), findsNothing);
  });

  testWidgets('a toddler finds a picture there, and the phone reads it out',
      (t) async {
    final readsOut = t.ensureSemantics();
    final now = DateTime.now();
    await t.pumpWidget(ProviderScope(
      overrides: [
        contentPauseProvider
            .overrideWith((_) async => const ContentPause(lessons: {'r'})),
        selectedChildProvider.overrideWith((_) async => Child(
            id: 1,
            nickname: 'نجمة',
            avatar: 'star',
            birthYear: now.year - 3,
            birthMonth: now.month)),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: LessonScreen(lessonId: 'r')),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('content_paused')), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    expect(
        find.bySemanticsLabel('نراجع هذا الدرس الآن. يرجع قريبًا إن شاء الله.'),
        findsOneWidget);
    expect(find.bySemanticsLabel('رجوع'), findsOneWidget);
    readsOut.dispose();
  });

  testWidgets('a paused story does not open', (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        contentPauseProvider.overrideWith(
            (_) async => const ContentPause(stories: {'s_dove_ant'})),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoryScreen(storyId: 's_dove_ant')),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('content_paused')), findsOneWidget);
    expect(find.text('نراجع هذه القصة الآن'), findsOneWidget);
    expect(find.text('ترجع قريبًا إن شاء الله.'), findsOneWidget);
  });
}
