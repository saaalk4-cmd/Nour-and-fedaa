import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/repositories/badge_repository.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/coloring.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/game_report.dart';
import 'package:buraq/domain/letter_trace.dart';
import 'package:buraq/domain/sentence_builder.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/domain/story_shelf.dart';
import 'package:buraq/domain/skills.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/app_font.dart';
import 'helpers/large_text.dart';
import 'helpers/shared_picture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadAppFont();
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

  test('a finished unit or level keeps the day of its last lesson', () async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 2,
        birthMonth: 1));
    final level = await SessionRepository().forLevel(CourseLevel.buraemSmall);
    final lessons = [for (final s in level) ...s.lessons];
    // أُتم آخرها ترتيبًا أولًا: العبرة بآخر يوم، لا بآخر درس في المنهج.
    final day = {
      for (final (i, l) in lessons.reversed.indexed) l: DateTime(2026, 3, 1 + i)
    };
    for (final MapEntry(key: l, value: on) in day.entries) {
      await ProgressRepository()
          .complete(childId: id, lessonId: l, stars: 3, now: on);
    }
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final r = await c.read(childReportProvider(id).future);
    final first = level.where((s) => s.unit == level.first.unit);
    expect(r.unitsDone.first,
        (first.first.unitTitle, day[first.first.lessons.first]));
    expect(r.levelsDone, [(CourseLevel.buraemSmall, day[lessons.first])]);
  });

  test('report shows the pages that are coloured now, in their order',
      () async {
    final id = await ChildRepository().add(ChildDraft(
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 6,
        birthMonth: 1));
    await SettingsRepository().write(
        ColoringBook.key(id),
        const ColoringBook()
            .withPage('sea', const PageFills(fills: {1: 2}, done: true))
            .withPage('mosque', const PageFills(fills: {1: 3}, done: true))
            // بدأها ولم يتمّها، وأتمّها ثم مسحها ليبدأ من جديد.
            .withPage('tree', const PageFills(fills: {1: 3}))
            .withPage('oasis', const PageFills(done: true))
            .encode());
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final r = await c.read(childReportProvider(id).future);
    expect(r.art.map((a) => a.$1.id), ['mosque', 'sea']);
    expect(r.art.first.$2, {1: 3});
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

  // تقرير فيه [report]، على شاشة طويلة تظهر فيها كل البطاقات.
  Future<void> open(WidgetTester t, ChildReport report) async {
    t.view.physicalSize = const Size(400, 3600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [childReportProvider(1).overrideWith((_) async => report)],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (_, page) =>
            Directionality(textDirection: TextDirection.rtl, child: page!),
        home: const ChildReportScreen(childId: 1),
      ),
    ));
    await t.pumpAndSettle();
  }

  ChildReport ofStar(
          {List<(String, DateTime?)> units = const [],
          List<(ColoringPage, Map<int, int>)> art = const []}) =>
      ChildReport(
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
        unitsDone: units,
        art: art,
      );

  testWidgets('a certificate opened later still says when it was earned',
      (t) async {
    await open(t, ofStar(units: [('صلاتي نوري', DateTime(2026, 3, 9))]));
    await t.tap(find.byKey(const Key('certificate_صلاتي نوري')));
    await t.pumpAndSettle();
    expect(find.textContaining('9/3/2026'), findsOneWidget);
  });

  testWidgets('the parent sends a page the child coloured', (t) async {
    // بلا لوحات: لا بطاقة فارغة.
    await open(t, ofStar());
    expect(find.byKey(const Key('report_art')), findsNothing);

    await t.pumpWidget(const SizedBox());
    await open(
        t,
        ofStar(art: [
          (coloringPageById('mosque')!, const {1: 2}),
          (coloringPageById('sea')!, const {1: 3}),
        ]));
    expect(find.text('كتاب التلوين: 2 من 8'), findsOneWidget);
    await t.tap(find.byKey(const Key('art_mosque')));
    await t.pumpAndSettle();
    expect(find.text('بألوان نجمة'), findsOneWidget);
    final sent = await pictureSharedBy(t, find.byKey(const Key('share_art')));
    expect(sent.text, 'لوحة «المسجد» بألوان نجمة، من تطبيق براق 🎨');
    expect(sent.width, greaterThanOrEqualTo(1080));
    expect(sent.seeThroughCorner, isFalse);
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

  /// التقرير على شاشة عرضها [width]، وخط الهاتف [font] من المعتاد.
  Future<void> show(WidgetTester t, double width, double font,
      {List<SkillStat> skills = const []}) async {
    final today = DateTime(2026, 12, 6, 12);
    t.view.physicalSize = Size(width, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        childReportProvider(1).overrideWith((_) async => ChildReport(
              child: Child(
                  id: 1,
                  nickname: 'نجمة',
                  avatar: 'star',
                  birthYear: today.year - 6,
                  birthMonth: 1),
              days: [
                for (var i = 6; i >= 0; i--)
                  (DateTime(2026, 12, 6 - i), 125 - i)
              ],
              bySection: const {'عربيتي': 2},
              skills: skills,
              recent: const [('حروفي 1', null)],
              badges: const [],
            )),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (c, page) => MediaQuery(
          data: MediaQuery.of(c).copyWith(
              textScaler:
                  AppTextScaler(TextScaler.linear(font), larger: false)),
          child: Directionality(textDirection: TextDirection.rtl, child: page!),
        ),
        home: const ChildReportScreen(childId: 1),
      ),
    ));
    // ومنها لحظات صعود الأعمدة.
    await t.pumpAndSettle(const Duration(milliseconds: 40));
    expect(t.takeException(), isNull, reason: '$width ×$font');
    expect(spoiledText(t), isEmpty, reason: '$width ×$font');
  }

  testWidgets('the numbers at the top stand in equal boxes, names centred',
      (t) async {
    for (final (width, font) in [(360.0, 1.0), (320.0, 2.0)]) {
      await show(t, width, font);
      final boxes = <Rect>[];
      for (final name in ['دقائق', 'أيام نشاط', 'شارات']) {
        boxes.add(t.getRect(find
            .ancestor(of: find.text(name), matching: find.byType(DecoratedBox))
            .first));
        expect(
            t.getCenter(find.text(name)).dx, closeTo(boxes.last.center.dx, 1),
            reason: name);
        expect(
            t
                .renderObject<RenderParagraph>(find.descendant(
                    of: find.text(name), matching: find.byType(RichText)))
                .textAlign,
            TextAlign.center);
      }
      expect({
        for (final b in boxes) (b.top.round(), b.height.round())
      }, hasLength(1), reason: '$width ×$font');
    }
  });

  testWidgets('the week keeps its numbers and names, on any screen and text',
      (t) async {
    for (final (width, font) in [
      (360.0, 1.0),
      (360.0, 1.15),
      (360.0, 1.3),
      (360.0, 2.0),
      (320.0, 2.0),
      (411.0, 1.3),
      (411.0, 1.5),
      (800.0, 1.0),
      (800.0, 1.5),
      (800.0, 2.0),
    ]) {
      await show(t, width, font);
      expect(find.text('125'), findsOneWidget);
      expect(find.text('الجمعة'), findsOneWidget);
      final asked = AppTextScaler(TextScaler.linear(font)).scale(11);
      expect(textSizes(t)['الجمعة'], greaterThanOrEqualTo(asked * 0.79),
          reason: '$width ×$font');
    }
  });

  testWidgets('a track is named in full size, its state beside or under it',
      (t) async {
    const name = 'أحكام التجويد', other = 'فقه عباداتي';
    const skills = [
      SkillStat(id: 'tajweed', title: name, done: 1, total: 14),
      SkillStat(id: 'fiqh', title: other, done: 9, total: 14),
    ];
    const state = 'في البداية (1 من 14)';
    for (final (width, font, beside) in [
      (411.0, 1.0, true),
      (360.0, 1.0, true),
      (360.0, 2.0, false),
      (320.0, 2.0, false),
      (800.0, 2.0, true),
    ]) {
      await show(t, width, font, skills: skills);
      final reason = '$width ×$font';
      final sizes = textSizes(t);
      final full = AppTextScaler(TextScaler.linear(font)).scale(14);
      expect(sizes[name], full, reason: reason);
      expect(sizes[other], full, reason: reason);
      final title = t.getRect(find.text(name));
      final under = t.getRect(find.text(state));
      expect(under.top < title.bottom, beside, reason: reason);
      if (!beside) continue;
      // الاسم في أول السطر، والحالة في آخره فوق آخر الشريط.
      final row = t.getRect(find.byKey(const Key('skill_tajweed')));
      expect(title.right, closeTo(row.right, 0.1), reason: reason);
      expect(under.left, closeTo(row.left, 0.1), reason: reason);
    }
  });
}
