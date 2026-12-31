import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/family_challenge.dart';
import 'package:buraq/domain/skills.dart';
import 'package:buraq/features/home/next_lesson.dart';
import 'package:buraq/features/home/teen_home.dart';
import 'package:buraq/features/home/track_progress.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// دروس قسم في فئة، كما في فهرس التطبيق.
Set<String> _ids(String band, Set<String> sections) => {
      for (final r in (jsonDecode(
              File('assets/content/lesson_index.json').readAsStringSync())
          as Map)['lessons'] as List)
        if (r[2] == band && sections.contains(r[1])) r[0] as String
    };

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

  Future<(ProviderContainer, int)> kid(int age, Iterable<String> done,
      {Set<String> paused = const {}}) async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'ن',
        avatar: 'star',
        birthYear: DateTime.now().year - age,
        birthMonth: 1));
    for (final l in done) {
      await ProgressRepository().complete(childId: id, lessonId: l, stars: 3);
    }
    final c = ProviderContainer(
        overrides: [pausedLessonsProvider.overrideWithValue(paused)]);
    addTearDown(c.dispose);
    c.read(selectedChildIdProvider.notifier).state = id;
    return (c, id);
  }

  group('a track', () {
    test('holds its section and the ones opened from inside it', () async {
      final own = _ids('murahiqun', {'quran'});
      final all = _ids('murahiqun', {'quran', 'tajweed', 'tadabbur'});
      expect(all.length, greaterThan(own.length));
      final (c, _) = await kid(13, own);
      final tracks = await c.read(trackProgressProvider.future);
      expect(tracks.keys, SectionIds.all.toSet());
      expect(tracks['quran']!.done, own.length);
      expect(tracks['quran']!.total, all.length);
      expect(tracks['prayer']!.done, 0);
      expect(tracks['prayer']!.total,
          _ids('murahiqun', {'prayer', 'fiqh'}).length);
    });

    test('is not moved by lessons of a younger age', () async {
      final (c, _) = await kid(13, _ids('atfal', {'arabic'}));
      final tracks = await c.read(trackProgressProvider.future);
      expect(tracks['arabic']!.done, 0);
    });

    test('forgets a lesson that Buraq paused', () async {
      final adhkar = _ids('murahiqun', {'adhkar'}).toList()..sort();
      final (c, _) =
          await kid(13, adhkar.take(2), paused: {adhkar.first, adhkar.last});
      final s = (await c.read(trackProgressProvider.future))['adhkar']!;
      expect((s.done, s.total), (1, adhkar.length - 2));
    });

    test('grows when a lesson ends, with the home open under it', () async {
      final lesson = _ids('murahiqun', {'adhkar'}).first;
      final (c, id) = await kid(13, const []);
      c.listen(trackProgressProvider, (_, __) {});
      Future<int> done() async =>
          (await c.read(trackProgressProvider.future))['adhkar']!.done;
      expect(await done(), 0);
      await ProgressRepository()
          .complete(childId: id, lessonId: lesson, stars: 3);
      c.invalidate(selectedChildProvider); // كما تفعل شاشة الدرس
      expect(await done(), 1);
    });

    test('says 100% only when nothing is left', () {
      SkillStat s(int done, int total) =>
          SkillStat(id: 'x', title: 'x', done: done, total: total);
      expect(s(0, 25).percent, 0);
      expect(s(1, 3).percent, 33);
      expect(s(199, 200).percent, 99);
      expect(s(25, 25).percent, 100);
      expect(s(0, 0).percent, 0);
    });
  });

  testWidgets('the teen home shows how far each track has gone', (t) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SkillStat s(String id, int done, int total) =>
        SkillStat(id: id, title: id, done: done, total: total);
    await t.pumpWidget(ProviderScope(
      overrides: [
        dueReviewProvider.overrideWith((_) async => const []),
        familyChallengeProvider.overrideWith(
            (_) async => const FamilyChallenge(done: 3, goal: 4, kids: 2)),
        todaySessionProvider.overrideWith((_) async => null),
        trackProgressProvider.overrideWith((_) async => {
              'quran': s('quran', 12, 30),
              'adhkar': s('adhkar', 6, 6),
            }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TeenHome(
            child: Child(
                id: 1,
                nickname: 'نجمة',
                avatar: 'star',
                birthYear: DateTime.now().year - 13,
                birthMonth: 1),
            enabled: const {},
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    (String, double) track(String id) {
      final f = find.byKey(Key('track_$id'));
      return (
        t
            .widget<Text>(find.descendant(
                of: f, matching: find.byKey(const Key('track_percent'))))
            .data!,
        t
            .widget<GlossyBar>(
                find.descendant(of: f, matching: find.byType(GlossyBar)))
            .value
      );
    }

    expect(track('quran'), ('40%', 0.4));
    expect(track('adhkar'), ('100%', 1.0));
    expect(track('arabic'), ('0%', 0.0));
  });

  test('the report counts a skill in the lessons of the age he is in now',
      () async {
    // أتمّ عربية الأطفال كلها ثم كبر إلى الناشئة: عربيته الجديدة لم تبدأ بعد.
    final (c, id) = await kid(9, [
      ..._ids('atfal', {'arabic'}),
      _ids('nashia', {'akhlaq'}).first,
    ]);
    final r = await c.read(childReportProvider(id).future);
    (int, int) skill(String s) {
      final k = r.skills.firstWhere((x) => x.id == s);
      return (k.done, k.total);
    }

    expect(skill('arabic'), (0, _ids('nashia', {'arabic'}).length));
    expect(skill('akhlaq'), (1, _ids('nashia', {'akhlaq'}).length));
    expect(skill('tajweed'), (0, _ids('nashia', {'tajweed'}).length));
  });

  group('the extra lesson', () {
    test('goes on to the sections inside a section', () async {
      // أتمّ الأقسام الستة: بقي ما بداخلها، التجويد والتدبّر والفقه وأسماء الله.
      final main = _ids('nashia', SectionIds.all.toSet());
      final inside = _ids('nashia', {'tajweed', 'tadabbur', 'fiqh', 'asma'});
      final (c, id) = await kid(9, main);
      final next = await c.read(nextLessonProvider.future);
      expect(
          (next.done, next.total), (main.length, main.length + inside.length));
      expect(inside, contains(next.lesson!.id));
      for (final l in inside) {
        await ProgressRepository().complete(childId: id, lessonId: l, stars: 3);
      }
      c.invalidate(nextLessonProvider);
      final last = await c.read(nextLessonProvider.future);
      expect(last.lesson, isNull);
      expect(last.done, last.total);
    });

    test('finishes a section before what is inside it', () async {
      final prayer = _ids('nashia', {'prayer'}).toList()..sort();
      final others = _ids('nashia',
          {...SectionIds.all, 'tajweed', 'tadabbur'}..remove('prayer'));
      final (c, id) = await kid(9, [...others, ...prayer.skip(1)]);
      expect(
          (await c.read(nextLessonProvider.future)).lesson!.id, prayer.first);
      await ProgressRepository()
          .complete(childId: id, lessonId: prayer.first, stars: 3);
      c.invalidate(nextLessonProvider);
      expect((await c.read(nextLessonProvider.future)).lesson!.section, 'fiqh');
    });

    test('stays out of what is inside a section the parent turned off',
        () async {
      for (final s in SectionIds.all) {
        await SettingsRepository().setSectionEnabled(s, s == 'akhlaq');
      }
      final (c, _) = await kid(9, _ids('nashia', {'akhlaq'}));
      final next = await c.read(nextLessonProvider.future);
      expect(next.lesson, isNull);
      expect(next.total, _ids('nashia', {'akhlaq'}).length);
    });
  });
}
