import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/features/session/course_map_screen.dart';
import 'package:buraq/features/session/session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  test('course progress counts finished sessions and finds the current one', () {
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
    expect(find.text('أنهيت ٢ من ٢٠ حصة'), findsOneWidget);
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
    {required Set<String> done, required int total, bool textFree = false}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  const s = CourseSession(n: 5, unit: 1, unitTitle: 'u', lessons: ['a', 'b']);
  await t.pumpWidget(ProviderScope(
    overrides: [
      sessionByNumberProvider(5).overrideWith((_) async =>
          (session: s, done: done, total: total, textFree: textFree)),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const Directionality(
          textDirection: TextDirection.rtl, child: SessionScreen(number: 5)),
    ),
  ));
  await t.pumpAndSettle();
}

void sessionDoneTests() {
  testWidgets('no celebration while a lesson is left', (t) async {
    await _showSession(t, done: {'a'}, total: 70);
    expect(find.byKey(const Key('session_done')), findsNothing);
  });

  testWidgets('finished session celebrates and offers the next one', (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 70);
    expect(find.byKey(const Key('session_done')), findsOneWidget);
    expect(find.text('أحسنت! أتممت الحصة ٥'), findsOneWidget);
    expect(find.byKey(const Key('next_session_button')), findsOneWidget);
  });

  testWidgets('last session has no next button', (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 5);
    expect(find.byKey(const Key('session_done')), findsOneWidget);
    expect(find.byKey(const Key('next_session_button')), findsNothing);
  });

  testWidgets('toddlers get the celebration without text', (t) async {
    await _showSession(t, done: {'a', 'b'}, total: 70, textFree: true);
    expect(find.text('🎉'), findsOneWidget);
    expect(find.textContaining('أحسنت'), findsNothing);
    expect(find.text('▶️'), findsWidgets);
  });
}
