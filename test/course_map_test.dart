import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/session/course_map_screen.dart';
import 'package:buraq/features/session/session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:buraq/features/onboarding/ready_screen.dart';

import 'helpers/app_font.dart';
import 'helpers/emoji_finder.dart';
import 'helpers/ink.dart';

List<CourseSession> _course() => [
      for (var n = 1; n <= 20; n++)
        CourseSession(
            n: n,
            unit: (n - 1) ~/ 10 + 1,
            unitTitle: n <= 10 ? 'الوحدة الأولى' : 'الوحدة الثانية',
            lessons: ['l${n}a', 'l${n}b'])
    ];

void main() {
  sessionDoneTests();

  testWidgets('ready screen opens session 1 with home behind it', (t) async {
    final router = GoRouter(initialLocation: '/ready', routes: [
      GoRoute(path: '/ready', builder: (_, __) => const ReadyScreen()),
      GoRoute(path: '/home', builder: (_, __) => const Text('home')),
      GoRoute(
          path: '/session/:n',
          builder: (_, s) => Text('session ${s.pathParameters['n']}')),
    ]);
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('start_first_session')));
    await t.pumpAndSettle();
    expect(find.text('session 1'), findsOneWidget);
    router.pop();
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
  test('course progress counts finished sessions and finds the current one',
      () {
    final all = _course();
    final done = {'l1a', 'l1b', 'l2a', 'l2b', 'l3a'};
    final p = courseProgress(all, done);
    expect(p.completed, 2);
    expect(p.total, 20);
    expect(p.current!.n, 3);
  });

  test('session state: done, current, started-ahead, locked', () {
    final all = _course();
    final done = {'l1a', 'l1b', 'l5a'};
    final cur = pickTodaySession(all, done);
    expect(sessionState(all[0], cur, done), SessionState.done);
    expect(sessionState(all[1], cur, done), SessionState.current);
    expect(sessionState(all[4], cur, done), SessionState.current);
    expect(sessionState(all[9], cur, done), SessionState.locked);
  });

  testWidgets('course map shows every unit, the summary, and locks the future',
      (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final all = _course();
    await t.pumpWidget(ProviderScope(
      overrides: [
        courseMapProvider.overrideWith(
            (_) async => (all: all, done: {'l1a', 'l1b', 'l2a', 'l2b'})),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        home: const Directionality(
            textDirection: TextDirection.rtl, child: CourseMapScreen()),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('أنهيت 2 من 20 حصة'), findsOneWidget);
    expect(find.byKey(const Key('course_unit_1')), findsOneWidget);
    expect(find.byKey(const Key('course_unit_2'), skipOffstage: false),
        findsOneWidget);
    // الحصة الثالثة حالية تُفتح، والرابعة مقفلة.
    final third = t.widget<InkWell>(find.byKey(const Key('course_session_3')));
    final fourth = t.widget<InkWell>(find.byKey(const Key('course_session_4')));
    expect(third.onTap, isNotNull);
    expect(fourth.onTap, isNull);
    expect(t.takeException(), isNull);
  });
}

Future<void> _showSession(WidgetTester t,
    {required Set<String> done,
    required int total,
    bool textFree = false,
    bool unitDone = false}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  const s = CourseSession(n: 5, unit: 1, unitTitle: 'u', lessons: ['a', 'b']);
  await t.pumpWidget(ProviderScope(
    overrides: [
      sessionByNumberProvider(5).overrideWith((_) async => (
            session: s,
            done: done,
            total: total,
            textFree: textFree,
            unitDone: unitDone
          )),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const Directionality(
          textDirection: TextDirection.rtl, child: SessionScreen(number: 5)),
    ),
  ));
  await t.pumpAndSettle();
}

/// أطول أسماء الدروس في حصص من يقرؤون، وما فيه أطول الكلمات.
List<Lesson> _longTitles() {
  final all = <String, Lesson>{};
  for (final f in Directory('assets/content/sessions').listSync()) {
    if (f.path.contains('buraem')) continue;
    for (final s
        in CourseSession.listFromJsonString((f as File).readAsStringSync())) {
      for (final id in s.lessons) {
        final l = Lesson.fromJsonString(
            File('assets/content/lessons/$id.json').readAsStringSync());
        all[l.title] ??= l;
      }
    }
  }
  int word(Lesson l) =>
      l.title.split(' ').fold(0, (a, w) => w.length > a ? w.length : a);
  final titles = all.values.toList();
  return {
    ...(titles..sort((a, b) => b.title.length - a.title.length)).take(24),
    ...(titles..sort((a, b) => word(b) - word(a))).take(16),
  }.toList();
}

void sessionDoneTests() {
  group('the lesson tile', () {
    setUpAll(loadAppFont);
    for (final (width, scale) in [
      (360.0, 1.0),
      (320.0, 1.0),
      (360.0, 1.3),
      (320.0, 2.0),
    ]) {
      testWidgets('shows its whole title at $width wide, text x$scale',
          (t) async {
        t.view.physicalSize = Size(width, 900);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final wrong = <String>[];
        final lessons = _longTitles();
        for (var i = 0; i + 1 < lessons.length; i += 2) {
          final pair = [lessons[i], lessons[i + 1]];
          await t.pumpWidget(ProviderScope(
            key: UniqueKey(),
            overrides: [
              sessionByNumberProvider(5).overrideWith((_) async => (
                    session: CourseSession(
                        n: 5,
                        unit: 1,
                        unitTitle: 'u',
                        lessons: [for (final l in pair) l.id]),
                    done: <String>{},
                    total: 70,
                    textFree: false,
                    unitDone: false
                  )),
              for (final l in pair)
                lessonProvider(l.id).overrideWith((_) async => l),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              builder: (context, page) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      textScaler:
                          AppTextScaler(MediaQuery.textScalerOf(context))),
                  child: page!),
              home: const Directionality(
                  textDirection: TextDirection.rtl,
                  child: SessionScreen(number: 5)),
            ),
          ));
          await t.pump();
          await t.pump(const Duration(seconds: 1));
          wrong.addAll(await outsideCards(t));
          for (final (n, l) in pair.indexed) {
            final tile = find.byKey(Key('session_lesson_$n'));
            final words = find.descendant(
                of: tile,
                matching: find.descendant(
                    of: find.text(l.title), matching: find.byType(RichText)));
            final p = t.renderObject<RenderParagraph>(words);
            bool broken(Match m) =>
                {
                  for (final b in p.getBoxesForSelection(
                      TextSelection(baseOffset: m.start, extentOffset: m.end)))
                    b.top.round()
                }.length >
                1;
            final inside = t.getRect(tile).contains(t.getTopLeft(words)) &&
                t.getRect(tile).contains(t.getBottomLeft(words));
            if (p.didExceedMaxLines) wrong.add('مقطوع: ${l.title}');
            if (!inside) wrong.add('خارج البطاقة: ${l.title}');
            if (RegExp(r'\S+').allMatches(l.title).any(broken)) {
              wrong.add('كلمة منقسمة: ${l.title}');
            }
          }
          expect(t.takeException(), isNull);
        }
        expect(wrong, isEmpty);
      });
    }
  });

  testWidgets('no celebration while a lesson is left', (t) async {
    await _showSession(t, done: {'a'}, total: 70);
    expect(find.byKey(const Key('session_done')), findsNothing);
  });

  testWidgets('finished session celebrates and offers the next one', (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 70);
    expect(find.byKey(const Key('session_done')), findsOneWidget);
    expect(find.textContaining('أتممت الحصة 5'), findsOneWidget);
    expect(find.byKey(const Key('unit_done')), findsNothing);
    expect(find.byKey(const Key('next_session_button')), findsOneWidget);
  });

  testWidgets('last session of a finished unit gets the unit celebration',
      (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 70, unitDone: true);
    expect(find.byKey(const Key('unit_done')), findsOneWidget);
    expect(find.text('أتممت وحدة «u» كاملة!'), findsOneWidget);
  });

  testWidgets('last session has no next button', (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 5);
    expect(find.byKey(const Key('session_done')), findsOneWidget);
    expect(find.byKey(const Key('next_session_button')), findsNothing);
  });

  testWidgets('toddlers get the celebration without text', (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 70, textFree: true);
    expect(findEmoji('🎉'), findsOneWidget);
    expect(find.textContaining('أتممت'), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const Key('next_session_button')),
            matching: find.byIcon(Icons.play_arrow_rounded)),
        findsOneWidget);
  });
}
