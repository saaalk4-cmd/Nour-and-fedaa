import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/data/repositories/placement_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/level_check.dart';
import 'package:buraq/features/home/next_lesson.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_test').path);
  });

  Future<(ProviderContainer, int)> kid(int age) async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'ن',
        avatar: 'star',
        birthYear: DateTime.now().year - age,
        birthMonth: 1));
    final c = ProviderContainer();
    c.read(selectedChildIdProvider.notifier).state = id;
    return (c, id);
  }

  placementTests();
  openingTests();

  test('5-7: starts with Arabic, then balances toward the weakest skill',
      () async {
    final (c, id) = await kid(6);
    addTearDown(c.dispose);
    var next = await c.read(nextLessonProvider.future);
    expect(next.lesson!.id, 'a_arabic_letters_1');
    expect(next.done, 0);
    expect(next.total, greaterThan(10));

    await ProgressRepository()
        .complete(childId: id, lessonId: 'a_arabic_letters_1', stars: 3);
    c.invalidate(nextLessonProvider);
    next = await c.read(nextLessonProvider.future);
    // العربية تقدّمت؛ الصلاة الآن أضعف مهارة (ثاني الأقسام في الترتيب).
    expect(next.lesson!.section, SectionIds.prayer);
    expect(next.done, 1);
  });

  test('a section turned off by the parent is skipped', () async {
    await SettingsRepository().setSectionEnabled(SectionIds.arabic, false);
    final (c, _) = await kid(6);
    addTearDown(c.dispose);
    final next = await c.read(nextLessonProvider.future);
    expect(next.lesson!.section, isNot(SectionIds.arabic));
  });

  test('a home left before it was ready does not freeze the next one',
      () async {
    final (c, _) = await kid(6);
    addTearDown(c.dispose);
    // على هاتف بطيء: فتح الرئيسية وتركها قبل أن يُحسب كارتها.
    c.listen(nextLessonProvider, (_, __) {}).close();
    await Future<void>.delayed(const Duration(milliseconds: 500));

    final card = c.listen(nextLessonProvider, (_, __) {});
    final first = await c.read(nextLessonProvider.future);
    expect(first.lesson!.section, SectionIds.arabic);
    await SettingsRepository().setSectionEnabled(SectionIds.arabic, false);
    c.invalidate(sectionStatesProvider);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(card.read().value!.lesson!.section, isNot(SectionIds.arabic));
  });

  test('what is done is read once, not lesson by lesson', () async {
    // عشرات الدروس، والرئيسية تُفتح كثيرًا: لا سؤال لقاعدة البيانات عن كل درس.
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'ن',
        avatar: 'star',
        birthYear: DateTime.now().year - 6,
        birthMonth: 1));
    final c = ProviderContainer(overrides: [
      progressRepositoryProvider.overrideWithValue(_OnlyTheList()),
    ]);
    addTearDown(c.dispose);
    c.read(selectedChildIdProvider.notifier).state = id;
    final next = await c.read(nextLessonProvider.future);
    expect(next.done, 1);
    expect(next.lesson!.section, SectionIds.prayer);
  });

  test('12-14 gets its own band lessons', () async {
    final (c, _) = await kid(13);
    addTearDown(c.dispose);
    final next = await c.read(nextLessonProvider.future);
    expect(next.lesson!.id, startsWith('m_'));
  });
}

class _OnlyTheList implements ProgressRepository {
  @override
  Future<List<(String, DateTime?)>> completed(int childId) async =>
      [('a_arabic_letters_1', null)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void openingTests() {
  Future<String> opens(WidgetTester t, NextLesson next,
      {Map<String, bool> sections = const {}}) async {
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Consumer(
          builder: (context, ref, _) => TextButton(
              onPressed: () => openNextLesson(context, ref),
              child: const Text('الكارت')),
        ),
        routes: [
          for (final path in ['lesson/:id', 'section/:id', 'course'])
            GoRoute(
                path: path, builder: (_, state) => Text(state.uri.toString())),
        ],
      ),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        nextLessonProvider.overrideWith((_) async => next),
        activeSectionStatesProvider.overrideWith((_) async => sections),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await t.tap(find.text('الكارت'));
    await t.pumpAndSettle();
    return t.widget<Text>(find.byType(Text).last).data!;
  }

  testWidgets('the card may be gone when the child comes back', (t) async {
    // عند منتصف ليلة الجمعة يحلّ كارت الجمعة محل كارت التحدّي، والدرس مفتوح.
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => ValueListenableBuilder(
          valueListenable: there,
          builder: (_, shown, __) => shown
              ? Consumer(
                  builder: (context, ref, _) => TextButton(
                      onPressed: () => openNextLesson(context, ref),
                      child: const Text('الكارت')))
              : const Text('كارت آخر'),
        ),
        routes: [
          GoRoute(path: 'course', builder: (_, __) => const Text('الخريطة')),
        ],
      ),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      overrides: [
        nextLessonProvider
            .overrideWith((_) async => const NextLesson(done: 0, total: 0)),
        activeSectionStatesProvider.overrideWith(
            (_) async => {for (final id in nextLessonSectionOrder) id: false}),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await t.tap(find.text('الكارت'));
    await t.pumpAndSettle();
    there.value = false;
    await t.pumpAndSettle();
    router.pop();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('كارت آخر'), findsOneWidget);
  });

  testWidgets('the card opens the lesson, or the first section still open',
      (t) async {
    final lesson = Lesson.fromJsonString(
        File('assets/content/lessons/a_arabic_letters_1.json')
            .readAsStringSync());
    const all = NextLesson(done: 9, total: 9);
    expect(await opens(t, NextLesson(lesson: lesson, done: 0, total: 9)),
        '/lesson/a_arabic_letters_1');
    expect(await opens(t, all), '/section/arabic');
    // ما أوقفه ولي الأمر لا يُفتح، ولو أتمّ الطفل كل شيء.
    expect(await opens(t, all, sections: {'arabic': false}), '/section/prayer');
    expect(
        await opens(t, const NextLesson(done: 0, total: 0),
            sections: {for (final id in nextLessonSectionOrder) id: false}),
        '/course');
  });
}

void placementTests() {
  Future<Lesson> next(Placement placement, {int age = 6}) async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'ن',
        avatar: 'star',
        birthYear: DateTime.now().year - age,
        birthMonth: 1));
    await PlacementRepository().save(id, placement);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(selectedChildIdProvider.notifier).state = id;
    return (await c.read(nextLessonProvider.future)).lesson!;
  }

  test('the level test result skips to the child level in that track',
      () async {
    final l =
        await next(const Placement(band: AgeBand.atfal, levels: {'arabic': 2}));
    expect(l.id, 'a_arabic_words_1');
    expect(l.level, 2);
  });

  test('a level-3 placement starts at the first level-3 lesson', () async {
    final l =
        await next(const Placement(band: AgeBand.atfal, levels: {'arabic': 3}));
    expect(l.id, 'a_arabic_l3_build');
  });

  test('a result from a younger age does not skip lessons of the new one',
      () async {
    final l = await next(
        const Placement(band: AgeBand.atfal, levels: {'arabic': 3}),
        age: 9);
    expect(l.band, AgeBand.nashia);
    expect(l.level, 1);
  });

  const at3 = Placement(
      band: AgeBand.atfal, levels: {'arabic': 3, 'salah': 3, 'quran': 1});

  test('a section without the child level starts at its hardest lessons',
      () async {
    final prayer = await LessonRepository().bySection('prayer', AgeBand.atfal);
    expect(prayer.last.level, 2, reason: 'صلاة الأطفال مستويان');
    expect(pickByPlacement(prayer, at3).level, 2,
        reason: 'من أجاب كل الأسئلة لا يعود إلى أول درس');
    // أتمّ دروس مستواه: ينزل إلى الأقرب، لا إلى الحروف الأولى.
    final all = await LessonRepository().bySection('arabic', AgeBand.atfal);
    final below = all.where((l) => l.level < 3).toList();
    expect(pickByPlacement(below, at3).id, 'a_arabic_words_1');
    final first = all.where((l) => l.level == 1).toList();
    expect(pickByPlacement(first, at3).id, 'a_arabic_letters_1');
  });

  test('surahs the child already knows are not the next lesson', () async {
    final quran = await LessonRepository().bySection('quran', AgeBand.atfal);
    final order = [for (final l in quran) l.surahs.single];
    Lesson pick(Iterable<int> known) => pickByPlacement(
        quran, Placement(band: AgeBand.atfal, surahs: known.toSet()));
    expect(pick(const []).surahs, {order.first});
    // يحفظ الأولى والثالثة: تأتي الثانية، ثم الرابعة.
    expect(pick([order[0], order[2]]).surahs, {order[1]});
    expect(pick([order[0], order[1], order[2]]).surahs, {order[3]});
    // يحفظها كلها: يراجع أطولها، لا الفاتحة من جديد.
    expect(pick(order).level, quran.last.level);
  });
}
