import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/repositories/badge_repository.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/game_report.dart';
import 'package:buraq/domain/letter_trace.dart';
import 'package:buraq/domain/sentence_builder.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/domain/story_shelf.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

  test('last 7 days: oldest first, today last, missing days are zero',
      () async {
    final u = UsageRepository();
    final today = DateTime(2026, 11, 27, 15);
    await u.add(1, 120, now: today);
    await u.add(1, 60, now: today.subtract(const Duration(days: 3)));
    final days = await u.lastDays(1, 7, now: today);
    expect(days.length, 7);
    expect(days.last.$1, DateTime(2026, 11, 27));
    expect(days.last.$2, 120);
    expect(days[3].$2, 60);
    expect(days.first.$2, 0);
  });

  test('report groups finished lessons by section and lists recent ones',
      () async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 6,
        birthMonth: 1));
    final p = ProgressRepository();
    await p.complete(
        childId: id,
        lessonId: 'a_arabic_letters_1',
        stars: 3,
        now: DateTime(2026, 11, 25));
    await p.complete(
        childId: id,
        lessonId: 'a_akhlaq_truth',
        stars: 3,
        now: DateTime(2026, 11, 26));
    await BadgeRepository().evaluate(id);
    await UsageRepository().add(id, 300);

    final c = ProviderContainer();
    addTearDown(c.dispose);
    final r = await c.read(childReportProvider(id).future);
    expect(r.bySection, {'عربيتي': 1, 'أخلاقي': 1});
    expect(r.recent.first.$1, 'الصدق'); // الأحدث أولًا
    expect(r.weekMinutes, 5);
    expect(r.badges.map((b) => b.id), contains('first_lesson'));
    // سؤال لولي الأمر من آخر درس أتمّه
    expect(r.askAbout!.lesson, 'الصدق');
    expect(r.askAbout!.question, 'كسرتَ كوبًا بالخطأ. ماذا تفعل؟');
    expect(r.askAbout!.answer, 'أقول الحقيقة');
    expect(r.unitsDone, isEmpty);
  });

  test('report lists the stories the child finished, newest last', () async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 6,
        birthMonth: 1));
    // قصة حُذفت من التطبيق تُتجاهل.
    await SettingsRepository().write(StoryShelf.key(id),
        const StoryShelf(['s_dove_ant', 'gone', 's_elephant_spring']).encode());
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final r = await c.read(childReportProvider(id).future);
    expect(r.storiesRead.map((s) => s.id), ['s_dove_ant', 's_elephant_spring']);
    expect(r.storiesTotal, greaterThanOrEqualTo(3));
  });

  test('report reads the Arabic games from the child\'s saved books', () async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 6,
        birthMonth: 1));
    final settings = SettingsRepository();
    await settings.write(SentenceBook.key(id),
        const SentenceBook({SentenceLevel.easy: 3}).encode());
    await settings.write(
        TraceBook.key(id), const TraceBook({'ب': 2, 'ت': 3, 'ث': 1}).encode());
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final r = await c.read(childReportProvider(id).future);
    expect(r.games.map((g) => g.id),
        ['qaida', 'trace', 'balloons', 'words', 'sentences']);
    expect(r.games.firstWhere((g) => g.id == 'sentences').levels, [3, 0, 0]);
    expect(r.games.firstWhere((g) => g.id == 'trace').progress,
        'الحروف المكتوبة: 3 من 28');
    expect(r.games.firstWhere((g) => g.id == 'words').played, isFalse);
  });

  testWidgets('the report shows each Arabic game and one next step', (t) async {
    final semantics = t.ensureSemantics();
    final today = DateTime.now();
    final kid = Child(
        id: 1,
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: today.year - 6,
        birthMonth: 1);
    Widget screen(List<GameStat> games) => ProviderScope(
          overrides: [
            childReportProvider(1).overrideWith((_) async => ChildReport(
                  child: kid,
                  days: [
                    for (var i = 6; i >= 0; i--)
                      (today.subtract(Duration(days: i)), 0)
                  ],
                  bySection: const {},
                  recent: const [],
                  badges: const [],
                  games: games,
                )),
          ],
          child: const MaterialApp(
            home: Directionality(
                textDirection: TextDirection.rtl,
                child: ChildReportScreen(childId: 1)),
          ),
        );
    t.view.physicalSize = const Size(800, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(screen(arabicGameStats(AgeBand.atfal,
        sentences: const SentenceBook({SentenceLevel.easy: 3}).encode(),
        trace: const TraceBook({'ب': 2}).encode())));
    await t.pumpAndSettle();
    expect(find.text('العربية باللعب'), findsOneWidget);
    for (final id in ['qaida', 'trace', 'balloons', 'words', 'sentences']) {
      expect(find.byKey(Key('report_game_$id')), findsOneWidget, reason: id);
    }
    expect(find.text('الحروف المكتوبة: 1 من 28'), findsOneWidget);
    // القاعدة والبالونات والكلمات لم يلعبها.
    expect(find.text('لم تُجرَّب بعد'), findsNWidgets(3));
    // نجوم كل مستوى يقرؤها قارئ الشاشة.
    expect(find.bySemanticsLabel('سهل: 3 من 3 نجوم'), findsOneWidget);
    expect(find.bySemanticsLabel('متوسط: لم يُلعب بعد'), findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('report_games_tip'))).data,
        'ثلاث نجوم في المستوى السهل من «رتّب الجملة»! '
        'شجّع طفلك على تجربة المستوى المتوسط.');

    // لم يلعب شيئًا: بداية تناسب عمره.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(screen(arabicGameStats(AgeBand.atfal)));
    await t.pumpAndSettle();
    expect(find.text('لم تُجرَّب بعد'), findsNWidgets(5));
    expect(t.widget<Text>(find.byKey(const Key('report_games_tip'))).data,
        contains('«ركّب اسم الصورة»'));
    semantics.dispose();
  });

  testWidgets('the report shows finished stories and a lesson to talk about',
      (t) async {
    Story story(String id) => Story.fromJsonString(
        File('assets/content/stories/$id.json').readAsStringSync());
    final read = [story('s_dove_ant'), story('s_yunus')];
    final today = DateTime.now();
    Widget screen(ChildReport report) => ProviderScope(
          overrides: [childReportProvider(1).overrideWith((_) async => report)],
          child: const MaterialApp(
            home: Directionality(
                textDirection: TextDirection.rtl,
                child: ChildReportScreen(childId: 1)),
          ),
        );
    ChildReport report(List<Story> stories) => ChildReport(
          child: Child(
              id: 1,
              nickname: 'نجمة',
              avatar: 'star',
              birthYear: today.year - 6,
              birthMonth: 1),
          days: [
            for (var i = 6; i >= 0; i--) (today.subtract(Duration(days: i)), 0)
          ],
          bySection: const {},
          recent: const [],
          badges: const [],
          storiesRead: stories,
          storiesTotal: 7,
        );
    t.view.physicalSize = const Size(800, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(screen(report(read)));
    await t.pumpAndSettle();
    expect(find.text('القصص المصوّرة: 2 من 7'), findsOneWidget);
    expect(find.text(read.first.title), findsOneWidget);
    // العلامة صورة: «✓» ليست في خط التطبيق.
    expect(find.textContaining('✓'), findsNothing);
    // عبرة آخر قصة ليتحدّث عنها ولي الأمر.
    expect(find.textContaining(read.last.title), findsWidgets);
    expect(t.widget<Text>(find.byKey(const Key('report_story_lesson'))).data,
        'العبرة: ${read.last.lesson}');

    // من قرأ قصصًا كثيرة: آخرها، وعدد ما قبلها.
    final many = [
      for (final f in Directory('assets/content/stories').listSync())
        Story.fromJsonString((f as File).readAsStringSync())
    ].take(20).toList();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(screen(report(many)));
    await t.pumpAndSettle();
    Finder inCard(String s) => find.descendant(
        of: find.byKey(const Key('report_stories')), matching: find.text(s));
    for (final (i, s) in many.reversed.indexed) {
      expect(inCard(s.title), i < 6 ? findsOneWidget : findsNothing);
    }
    expect(inCard('و14 قصة غيرها'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(screen(report(const [])));
    await t.pumpAndSettle();
    expect(find.text('القصص المصوّرة: 0 من 7'), findsOneWidget);
    expect(find.byKey(const Key('report_story_lesson')), findsNothing);
  });

  testWidgets('an answer that is a picture is drawn, not typed', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        childReportProvider(1).overrideWith((_) async => ChildReport(
              child: Child(
                  id: 1,
                  nickname: 'نجمة',
                  avatar: 'star',
                  birthYear: DateTime.now().year - 6,
                  birthMonth: 1),
              days: [
                for (var i = 6; i >= 0; i--)
                  (DateTime.now().subtract(Duration(days: i)), 0)
              ],
              bySection: const {},
              recent: const [],
              badges: const [],
              askAbout: (
                question: 'أين القمر؟',
                answer: '🌙',
                lesson: 'السماء'
              ),
            )),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: ChildReportScreen(childId: 1)),
      ),
    ));
    await t.pumpAndSettle();
    final box = find.byKey(const Key('ask_about'));
    // رمز في سطر كلام يظهر مربعًا فارغًا على هاتف قديم لا يعرفه.
    expect(
        find.descendant(of: box, matching: find.byType(Image)), findsOneWidget);
    expect(find.descendant(of: box, matching: find.textContaining('الإجابة:')),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('الإجابة: 🌙')), findsOneWidget);
  });

  testWidgets('report screen shows the week, sections and the retake button',
      (t) async {
    final child = Child(
        id: 1,
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 6,
        birthMonth: 1);
    final today = DateTime.now();
    final report = ChildReport(
      child: child,
      days: [
        for (var i = 6; i >= 0; i--) (today.subtract(Duration(days: i)), i)
      ],
      bySection: const {'عربيتي': 2},
      recent: const [('حروفي 1', null)],
      badges: const [],
    );
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [childReportProvider(1).overrideWith((_) async => report)],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: ChildReportScreen(childId: 1)),
      ),
    ));
    // التقرير بقى بطاقات أطول: شاشة طويلة عشان كل البطاقات تتبني.
    t.view.physicalSize = const Size(800, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpAndSettle();
    expect(find.textContaining('21 دقيقة'), findsOneWidget);
    expect(find.text('عربيتي'), findsOneWidget);
    expect(find.text('درسان'), findsOneWidget);
    expect(find.text('حروفي 1'), findsOneWidget);
    expect(find.byKey(const Key('retake_check')), findsOneWidget);
  });
}
