import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/core/widgets/stars_won.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/game_report.dart';
import 'package:buraq/domain/memory_game.dart';
import 'package:buraq/domain/word_search.dart';
import 'package:buraq/features/home/achievements_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/app_font.dart';

Future<void> _show(WidgetTester t, Achievements a, {double text = 1}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [achievementsProvider.overrideWith((_) async => a)],
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, page) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: AppTextScaler(TextScaler.linear(text))),
          child: page!),
      home: const Directionality(
          textDirection: TextDirection.rtl, child: AchievementsScreen()),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFont);

  testWidgets('the three boxes are one height, however long the number',
      (t) async {
    for (final text in [1.0, 1.3, 2.0]) {
      await _show(t, const Achievements(stars: 12450, streak: 5), text: text);
      final heights = [
        for (final name in ['نجوم', 'أيام متتالية', 'شارات'])
          t
              .getSize(find
                  .ancestor(
                      of: find.text(name), matching: find.byType(Container))
                  .first)
              .height,
      ];
      expect(heights.toSet(), hasLength(1), reason: '×$text $heights');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a new child sees a welcoming empty state', (t) async {
    await _show(t, const Achievements());
    expect(find.byKey(const Key('achievements_empty')), findsOneWidget);
    expect(find.byKey(const Key('mascot')), findsOneWidget);
    // الشارات على الرفّ مقفولة حتى يستحقها الطفل.
    expect(find.text('أول درس'), findsOneWidget);
    expect(find.byKey(const Key('badge_locked_first_lesson')), findsOneWidget);
  });

  testWidgets('learned surahs, hadiths and units are listed by name',
      (t) async {
    await _show(
        t,
        const Achievements(
          stars: 24,
          streak: 5,
          surahs: ['سورة الإخلاص', 'سورة الكوثر'],
          hadiths: ['أدب العطاس'],
          units: ['أنا مسلم'],
          otherLessons: 7,
          earned: {'first_lesson', 'first_unit'},
        ));
    expect(find.text('24'), findsOneWidget);
    expect(find.textContaining('من القرآن (2)'), findsOneWidget);
    expect(find.text('سورة الكوثر'), findsOneWidget);
    expect(find.text('أدب العطاس'), findsOneWidget);
    expect(find.text('أنا مسلم'), findsOneWidget);
    expect(find.text('7 دروس في العربية والصلاة والأخلاق'), findsOneWidget);
    expect(find.byKey(const Key('badge_earned_first_unit')), findsOneWidget);
    expect(find.byKey(const Key('badge_locked_full_course')), findsOneWidget);
    expect(find.text('2/8'), findsOneWidget);
    expect(find.byKey(const Key('achievements_empty')), findsNothing);
    // لم يلعب شيئًا: لا بطاقة ألعاب.
    expect(find.byKey(const Key('achievements_games')), findsNothing);
  });

  testWidgets('a long list shows the newest, and the rest on a tap', (t) async {
    final surahs = [for (var i = 1; i <= 20; i++) 'سورة رقم $i'];
    await _show(t, Achievements(surahs: surahs));
    expect(find.textContaining('من القرآن (20)'), findsOneWidget);
    expect(find.text('سورة رقم 8'), findsOneWidget);
    expect(find.text('سورة رقم 9'), findsNothing);
    await t.tap(find.text('و12 غيرها'));
    await t.pumpAndSettle();
    for (final s in surahs) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.textContaining('غيرها'), findsNothing);

    // ما لا يزيد إلا قليلًا يظهر كله، فلا يُطوى اسم أو اسمان.
    await t.pumpWidget(const SizedBox());
    await _show(t, Achievements(surahs: surahs.sublist(0, 10)));
    expect(find.text('سورة رقم 10'), findsOneWidget);
    expect(find.textContaining('غيرها'), findsNothing);
  });

  testWidgets('the games card shows the stars of each level and progress',
      (t) async {
    final semantics = t.ensureSemantics();
    await _show(
        t,
        const Achievements(games: [
          GameStat(
              id: 'wordsearch',
              emoji: '🔎',
              title: 'الكلمات المخفية',
              where: '',
              played: true,
              levels: [3, 2, 0]),
          GameStat(
              id: 'trace',
              emoji: '✏️',
              title: 'اكتب الحروف',
              where: '',
              played: true,
              done: 12,
              total: 28),
        ]));
    final card = find.byKey(const Key('achievements_games'));
    await t.scrollUntilVisible(card, 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('ألعابي (2)'), findsOneWidget);
    // نجوم بعدد ما ناله في كل مستوى: 3 + 2، وأربعة أماكن لم تُملأ بعد.
    final stars = t.widgetList<StarMark>(find.descendant(
        of: find.byKey(const Key('my_game_wordsearch')),
        matching: find.byType(StarMark)));
    expect(stars.where((s) => s.won), hasLength(5));
    expect(stars.where((s) => !s.won), hasLength(4));
    expect(
        find.descendant(
            of: find.byKey(const Key('my_game_trace')),
            matching: find.text('12/28')),
        findsOneWidget);
    // قارئ الشاشة يقرأ كل لعبة في جملة واحدة.
    expect(
        find.bySemanticsLabel('الكلمات المخفية: المستوى السهل 3 نجوم، '
            'المستوى المتوسط نجمتان، المستوى الصعب لم تلعبه بعد'),
        findsOneWidget);
    expect(find.bySemanticsLabel('اكتب الحروف: 12 من 28'), findsOneWidget);
    semantics.dispose();
  });

  group('from the saved game books', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() async {
      await AppDatabase.instance.close();
      await databaseFactory.setDatabasesPath(
          Directory.systemTemp.createTempSync('buraq_test').path);
    });

    test('achievements list the games the child played', () async {
      final id = await ChildRepository().add(ChildDraft(
          nickname: 'نجمة',
          avatar: 'star',
          birthYear: DateTime.now().year - 10,
          birthMonth: 1));
      final settings = SettingsRepository();
      await settings.write(WordSearchBook.key(id),
          const WordSearchBook({SearchLevel.easy: 3}).encode());
      await settings.write(MemoryBook.key(id),
          const MemoryBook({MemoryLevel.medium: 2}).encode());
      final c = ProviderContainer(
          overrides: [selectedChildIdProvider.overrideWith((_) => id)]);
      addTearDown(c.dispose);
      final a = await c.read(achievementsProvider.future);
      expect([for (final g in a.games) g.id], ['wordsearch', 'memory']);
      expect(a.games.last.levels, [0, 2, 0]);
    });

    test('a surah or a hadith met in several lessons is counted once',
        () async {
      final id = await ChildRepository().add(ChildDraft(
          nickname: 'نجمة',
          avatar: 'star',
          birthYear: DateTime.now().year - 13,
          birthMonth: 1));
      final day = DateTime(2026, 12, 1);
      for (final (i, lesson) in [
        'm2_s020_q', // سورة عبس
        'm2_s022_q', // سورة عبس
        'q_m_07', // التكوير
        'm2_s061_q', // مراجعة: النبأ
        'mr_salah_tahara', // لا صلاة بلا وضوء
        'fq_m_01', // الطهارة قبل الصلاة، وفيه الحديث نفسه
        'mr_iman_time', // نعمتان مغبون فيهما
      ].indexed) {
        await ProgressRepository().complete(
            childId: id,
            lessonId: lesson,
            stars: 3,
            now: day.add(Duration(hours: i)));
      }
      final c = ProviderContainer(
          overrides: [selectedChildIdProvider.overrideWith((_) => id)]);
      addTearDown(c.dispose);
      final a = await c.read(achievementsProvider.future);
      // الأحدث أولًا، والسورة باسمها لا باسم كل درس فيها.
      expect(a.surahs, ['النبأ', 'التكوير', 'عبس']);
      expect(a.hadiths, ['نعمتان مغبون فيهما', 'الطهارة قبل الصلاة']);
      expect(a.otherLessons, 0);
    });

    test('«سماء حفظي» opens from here for readers, not for toddlers', () async {
      for (final (age, open) in [(3, false), (6, true), (13, true)]) {
        final id = await ChildRepository().add(ChildDraft(
            nickname: 'نجمة',
            avatar: 'star',
            birthYear: DateTime.now().year - age,
            birthMonth: 1));
        final c = ProviderContainer(
            overrides: [selectedChildIdProvider.overrideWith((_) => id)]);
        addTearDown(c.dispose);
        final a = await c.read(achievementsProvider.future);
        expect(a.hifzChild, open ? id : null, reason: '$age');
      }
    });
  });
}
