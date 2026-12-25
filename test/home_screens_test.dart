import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/home_shared.dart';
import 'package:buraq/features/home/kids_home.dart';
import 'package:buraq/features/home/next_lesson.dart';
import 'package:buraq/features/home/teen_home.dart';
import 'package:buraq/features/home/toddler_home.dart';
import 'package:buraq/features/home/tween_home.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/family_challenge.dart';
import 'package:buraq/domain/friday.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/buttons_tappable.dart';
import 'helpers/emoji_finder.dart';

Child _childBornYearsAgo(int years) => Child(
      id: 1,
      nickname: 'نجمة',
      avatar: 'star',
      birthYear: DateTime.now().year - years,
      birthMonth: 1,
    );

Future<void> _show(WidgetTester t, Widget home,
    {List<String> dueIds = const [],
    CourseSession? today,
    bool courseDone = false,
    NextLesson? next}) async {
  t.view.physicalSize = const Size(1080, 2200);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      dueReviewProvider.overrideWith((_) async => dueIds),
      familyChallengeProvider.overrideWith(
          (_) async => const FamilyChallenge(done: 3, goal: 4, kids: 2)),
      todaySessionProvider.overrideWith((_) async => today == null
          ? null
          : (session: today, done: {today.lessons.first}, total: 70)),
      courseDoneProvider.overrideWith((_) async => courseDone),
      if (next != null) nextLessonProvider.overrideWith((_) async => next),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    ),
  ));
  await t.pump();
}

void main() {
  testWidgets('toddler review button shows only when something is due',
      (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(3), const {}));
    expect(find.byKey(const Key('review_button')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await _show(t, homeForBand(_childBornYearsAgo(3), const {}),
        dueIds: const ['t_adab_food']);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review_button')), findsOneWidget);
  });

  testWidgets(
      'toddler home shows today\'s session with one of two lessons done',
      (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(3), const {}),
        today: const CourseSession(
            n: 5, unit: 1, unitTitle: 'أنا وربي', lessons: ['a', 'b']));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today_session_button')), findsOneWidget);
    // درس تمّ صار زهرة، والآخر ما زال برعمًا.
    expect(findEmoji('🌸'), findsOneWidget);
    expect(findEmoji('🌱'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('kids home shows today\'s session card', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(6), const {}),
        today: const CourseSession(
            n: 12, unit: 2, unitTitle: 'ربي ونبيي', lessons: ['a', 'b']));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today_session_card')), findsOneWidget);
    expect(find.text('حصة اليوم'), findsOneWidget);
    expect(find.byKey(const Key('course_map_button')), findsOneWidget);
    expect(find.text('تحدّي الأسرة هذا الأسبوع'), findsOneWidget);
    expect(find.text('3 من 4 حصص'), findsOneWidget);
    expect(find.text('1 من درسين'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('the lesson outside today\'s session', () {
    final lesson = Lesson.fromJsonString(
        File('assets/content/lessons/a_arabic_letters_1.json')
            .readAsStringSync());
    String text(WidgetTester t, String key) => t
        .widget<RichText>(find.descendant(
            of: find.byKey(Key(key)), matching: find.byType(RichText)))
        .text
        .toPlainText();

    testWidgets('is called by its name, however little was done', (t) async {
      // من أتمّ حصصًا كثيرة ولم يفتح الأقسام بعد لا يُقال له «ابدأ أول درس».
      final next = NextLesson(lesson: lesson, done: 0, total: 30);
      await _show(t, homeForBand(_childBornYearsAgo(6), const {}), next: next);
      await t.pumpAndSettle();
      expect(text(t, 'continue_title'), 'درس إضافي: حروفي 1');
      await t.pumpWidget(const SizedBox());
      await _show(t, homeForBand(_childBornYearsAgo(13), const {}), next: next);
      await t.pumpAndSettle();
      expect(find.text('درس إضافي'), findsOneWidget);
      expect(text(t, 'teen_next_status'), 'حروفي 1');
    });

    testWidgets('says when all of them are done', (t) async {
      const next = NextLesson(done: 30, total: 30);
      await _show(t, homeForBand(_childBornYearsAgo(6), const {}), next: next);
      await t.pumpAndSettle();
      expect(text(t, 'continue_title'), 'أحسنت! أكملت كل الدروس الإضافية');
      await t.pumpWidget(const SizedBox());
      await _show(t, homeForBand(_childBornYearsAgo(13), const {}), next: next);
      await t.pumpAndSettle();
      expect(text(t, 'teen_next_status'), 'أكملت كل الدروس الإضافية');
    });

    testWidgets('is not offered when the parent turned every section off',
        (t) async {
      const next = NextLesson(done: 0, total: 0);
      for (final age in [6, 13]) {
        await _show(t, homeForBand(_childBornYearsAgo(age), const {}),
            next: next);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('extra_lesson')), findsNothing,
            reason: '$age');
        await t.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('a big family has a big goal', (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        familyChallengeProvider.overrideWith(
            (_) async => const FamilyChallenge(done: 7, goal: 15, kids: 3)),
      ],
      child: const MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl, child: FamilyChallengeCard())),
    ));
    await t.pump();
    expect(find.text('7 من 15 حصة'), findsOneWidget);
  });

  testWidgets('tween home shows today\'s session card', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(9), const {}),
        today: const CourseSession(
            n: 3, unit: 1, unitTitle: 'أنا مسلم', lessons: ['a', 'b']));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today_session_card')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('whoever finished the course is not given its last session again',
      (t) async {
    const last =
        CourseSession(n: 70, unit: 7, unitTitle: 'ختم جزء عمّ', lessons: ['a']);
    await _show(t, homeForBand(_childBornYearsAgo(13), const {}),
        today: last, courseDone: true, dueIds: const ['a']);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today_session_card')), findsNothing);
    expect(find.text('حصة اليوم'), findsNothing);
    expect(find.text('أتممت منهج براق كله!'), findsOneWidget);
    // وما يفعله بعده: يثبّت حفظه، ويعود إلى أي حصة يريدها.
    expect(find.byKey(const Key('course_done_hifz')), findsOneWidget);
    expect(find.byKey(const Key('course_done_map')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('age 3 gets the toddler home', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(3), const {}));
    expect(find.byType(ToddlerHome), findsOneWidget);
    expect(find.text('أهلًا يا نجمة'), findsOneWidget);
    expect(find.text('أسمع وأردد'), findsOneWidget);
    expect(find.text('حديقتي'), findsOneWidget);
  });

  testWidgets('age 6 gets the kids home with locked sections', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(6), const {}));
    expect(find.byType(KidsHome), findsOneWidget);
    expect(find.text('قرآني'), findsOneWidget);
    expect(find.text('ما لا يسع الطفل جهله'), findsOneWidget);
    expect(find.text('قريبًا إن شاء الله', skipOffstage: false), findsNothing);
  });

  testWidgets('age 9 gets the tween home', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(9), const {}));
    expect(find.byType(TweenHome), findsOneWidget);
    expect(find.text('تحدّي اليوم'), findsOneWidget);
    expect(find.text('هدف اليوم'), findsOneWidget);
  });

  testWidgets('on Friday the tween challenge becomes the Friday challenge',
      (t) async {
    FridayChallenge.now = () => DateTime(2026, 12, 4);
    addTearDown(() => FridayChallenge.now = () => DateTime(2026, 12, 5));
    await t.pumpWidget(ProviderScope(
      overrides: [
        dueReviewProvider.overrideWith((_) async => const []),
        familyChallengeProvider.overrideWith((_) async => null),
        todaySessionProvider.overrideWith((_) async => null),
        childActivityProvider
            .overrideWith((_) async => const ChildActivity(today: 2)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: homeForBand(_childBornYearsAgo(9), const {})),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('تحدّي الجمعة'), findsOneWidget);
    expect(find.text('تحدّي اليوم'), findsNothing);
    expect(find.text('2/3'), findsOneWidget);
  });

  testWidgets('the cards of the teen home do not touch', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(13), const {}));
    await t.pumpAndSettle();
    final small = t.getRect(find.byKey(const Key('open_tadabbur')));
    final next = t.getRect(find.byKey(const Key('family_challenge')));
    expect(next.top - small.bottom, greaterThanOrEqualTo(10));
  });

  testWidgets('age 13 gets the teen home', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(13), const {}));
    expect(find.byType(TeenHome), findsOneWidget);
    expect(find.text('مساراتي'), findsOneWidget);
    await t.scrollUntilVisible(find.text('اسأل ولي أمرك'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('اسأل ولي أمرك'), findsOneWidget);
  });

  testWidgets('a section the parent turned off is hidden', (t) async {
    await _show(t, homeForBand(_childBornYearsAgo(6), const {'quran': false}));
    expect(find.text('قرآني'), findsNothing);
    expect(find.text('صلاتي'), findsOneWidget);
  });

  // قارئ الشاشة: كل زر له اسم، وكل هدف لمس 48 بكسل على الأقل.
  for (final age in [3, 6, 9, 13]) {
    testWidgets('home for age $age meets tap-target and label guidelines',
        (t) async {
      final h = t.ensureSemantics();
      await _show(t, homeForBand(_childBornYearsAgo(age), const {}));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(buttonsTappableGuideline));
      h.dispose();
    });
  }
}
