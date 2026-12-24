import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/hifz_sky.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/listening.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/home/time_up_screen.dart';
import 'package:buraq/features/listening/listening_tile.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/app_font.dart';
import 'helpers/buttons_tappable.dart';

const _story = Story(
    id: 'a',
    title: 'قصة أولى',
    icon: '🌙',
    bands: {AgeBand.atfal},
    sourceType: 'general',
    sourceNote: '-',
    contentVerified: true,
    scenes: [
      StoryScene(emoji: '🌙', narration: '-'),
      StoryScene(emoji: '🌙', narration: '-'),
      StoryScene(emoji: '🌙', narration: '-'),
    ]);

const _surahs = ListeningShelf(surahs: [SurahPiece(1, 'الفاتحة')]);
const _stories = ListeningShelf(stories: [StoryPiece(_story)]);
const _both = ListeningShelf(
    surahs: [SurahPiece(1, 'الفاتحة')], stories: [StoryPiece(_story)]);

/// كل مكان يدخل منه الطفل إلى «ركن الاستماع».
void main() {
  setUpAll(loadAppFont);
  final day = DayPart.clock;
  tearDown(() => DayPart.clock = day);

  final tile = find.byKey(const Key('open_listening'));

  Future<void> open(WidgetTester t, Widget Function(Child) page,
      {int age = 6,
      ListeningShelf shelf = _both,
      int hour = 9,
      Size size = const Size(392, 850),
      double font = 1}) async {
    DayPart.clock = () => DateTime(2026, 12, 24, hour);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    final kid = Child(
        id: 1,
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - age,
        birthMonth: 1);
    final lesson = Lesson(
        id: 'q_x',
        title: 'سورة الإخلاص',
        icon: '⭐',
        band: kid.band(),
        sourceType: 'quran',
        contentVerified: true,
        steps: const [LessonStep(StepType.surah, surah: 112)]);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => page(kid)),
      GoRoute(
          path: '/listen',
          builder: (_, __) => const Material(child: Text('هنا'))),
    ]);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(ProviderScope(
      overrides: [
        selectedChildProvider.overrideWith((_) async => kid),
        listeningShelfProvider.overrideWith((_, __) async => shelf),
        hifzSkyProvider.overrideWith((_, __) async => const HifzSky([])),
        sectionLessonsProvider.overrideWith((_, __) async => [lesson]),
        lessonProvider.overrideWith((_, __) async => lesson),
        storiesProvider.overrideWith((_, __) async => const [_story]),
        allStoriesProvider.overrideWith((_) async => const [_story]),
        dueReviewProvider.overrideWith((_) async => const []),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
        builder: (c, page) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(font)),
          child: Directionality(textDirection: TextDirection.rtl, child: page!),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> goesThere(WidgetTester t, Finder door) async {
    await t.ensureVisible(door);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(door);
    await t.pumpAndSettle();
    expect(find.text('هنا'), findsOneWidget);
  }

  testWidgets('the door says what is inside', (t) async {
    Widget page(Child _) =>
        const Scaffold(body: Center(child: ListeningTile()));
    for (final (shelf, line) in [
      (_both, 'سور وقصص قبل النوم'),
      (_surahs, 'تلاوة هادئة قبل النوم'),
      (_stories, 'قصص قبل النوم'),
    ]) {
      await open(t, page, shelf: shelf);
      expect(find.text(line), findsOneWidget);
    }
    await goesThere(t, tile);
    await open(t, page, shelf: const ListeningShelf());
    expect(tile, findsNothing, reason: 'لا باب لركن فارغ');
  });

  testWidgets('the Quran section has the door, from five years on', (t) async {
    for (final (age, there) in [(3, false), (6, true), (13, true)]) {
      await open(t, (_) => const SectionScreen(sectionId: SectionIds.quran),
          age: age);
      expect(tile, there ? findsOneWidget : findsNothing, reason: '$age');
    }
    await goesThere(t, tile);
  });

  testWidgets('the stories have it, and the reviewer\'s drafts have not',
      (t) async {
    await open(t, (_) => const StoriesScreen());
    await goesThere(t, tile);
    await open(t, (_) => const StoriesScreen(drafts: true));
    expect(find.text('قصة أولى'), findsOneWidget);
    expect(tile, findsNothing);
  });

  testWidgets('it comes to the home in the evening', (t) async {
    for (final age in [6, 9, 13]) {
      for (final (hour, there) in [
        (9, false),
        (15, false),
        (18, true),
        (22, true)
      ]) {
        await open(t, (kid) => homeForBand(kid, const {}),
            age: age, hour: hour);
        expect(tile, there ? findsOneWidget : findsNothing,
            reason: '$age سنة، الساعة $hour');
      }
      await goesThere(t, tile);
    }
  });

  testWidgets('for toddlers it is the moon at the end of the day', (t) async {
    final semantics = t.ensureSemantics();
    final moon = find.byKey(const Key('routine_listen'));
    await open(t, (kid) => homeForBand(kid, const {}), age: 3, hour: 22);
    expect(tile, findsNothing, reason: 'باب بلا كلام');
    expect(find.bySemanticsLabel('ركن الاستماع'), findsOneWidget);
    await expectLater(t, meetsGuideline(buttonsTappableGuideline));
    expect(t.getSize(moon).width, greaterThanOrEqualTo(48));
    await goesThere(t, moon);
    await open(t, (kid) => homeForBand(kid, const {}),
        age: 3, shelf: const ListeningShelf());
    expect(moon, findsNothing);
    semantics.dispose();
  });

  testWidgets('it fits a small phone with big letters', (t) async {
    const small = Size(320, 568);
    for (final age in [3, 6, 9, 13]) {
      await open(t, (kid) => homeForBand(kid, const {}),
          age: age, hour: 21, size: small, font: 1.6);
      expect(t.takeException(), isNull, reason: 'رئيسية $age');
      await open(t, (_) => const TimeUpScreen(),
          age: age, size: small, font: 1.6);
      expect(t.takeException(), isNull, reason: 'انتهى الوقت $age');
      final parent = find.byKey(const Key('timeup_parent'));
      await t.ensureVisible(parent);
      await t.pump();
      expect(parent.hitTestable(), findsOneWidget);
    }
  });

  testWidgets('it stays open when the screen time is over', (t) async {
    final semantics = t.ensureSemantics();
    await open(t, (_) => const TimeUpScreen());
    expect(find.text('سور وقصص قبل النوم'), findsOneWidget);
    await goesThere(t, tile);
    await open(t, (_) => const TimeUpScreen(), age: 3);
    expect(find.text('ركن الاستماع'), findsNothing, reason: 'باب بلا كلام');
    expect(find.bySemanticsLabel('ركن الاستماع'), findsOneWidget);
    await expectLater(t, meetsGuideline(buttonsTappableGuideline));
    await goesThere(t, tile);
    semantics.dispose();
  });
}
