import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:buraq/features/session/course_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/buttons_tappable.dart';

/// قارئ الشاشة (TalkBack): كل زرار له اسم، وكل هدف لمس 48 بكسل على الأقل.
Future<void> _check(WidgetTester t, Widget home,
    {List<Override> overrides = const []}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  final h = t.ensureSemantics();
  await t.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    ),
  ));
  await t.pumpAndSettle();
  await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(t, meetsGuideline(androidTapTargetGuideline));
  await expectLater(t, meetsGuideline(buttonsTappableGuideline));
  h.dispose();
}

Widget _step(Widget w) => Scaffold(body: w);

void main() {
  testWidgets('match game', (t) async {
    await _check(
        t,
        _step(MatchStepView(
          step: LessonStep.fromJson({
            'type': 'match',
            'pairs': [
              ['🦆', 'بطة'],
              ['🍎', 'تفاحة']
            ]
          }),
          textFree: false,
          onSolved: () {},
        )));
  });

  testWidgets('order game', (t) async {
    await _check(
        t,
        _step(OrderStepView(
          step: LessonStep.fromJson({
            'type': 'order',
            'items': ['النية', 'غسل الكفين', 'المضمضة']
          }),
          textFree: false,
          onSolved: () {},
        )));
  });

  testWidgets('memory game', (t) async {
    await _check(
        t,
        _step(MemoryStepView(
          step: LessonStep.fromJson({
            'type': 'memory',
            'cards': ['🕌', '📖']
          }),
          onSolved: () {},
        )));
  });

  testWidgets('course map', (t) async {
    final all = [
      for (var n = 1; n <= 20; n++)
        CourseSession(
            n: n,
            unit: (n - 1) ~/ 10 + 1,
            unitTitle: 'وحدة',
            lessons: ['l${n}a', 'l${n}b'])
    ];
    await _check(t, const CourseMapScreen(), overrides: [
      courseMapProvider
          .overrideWith((_) async => (all: all, done: {'l1a', 'l1b'})),
    ]);
  });

  testWidgets('parent report', (t) async {
    final today = DateTime.now();
    final report = ChildReport(
      child: Child(
          id: 1,
          nickname: 'نجمة',
          avatar: 'star',
          birthYear: today.year - 8,
          birthMonth: 1),
      days: [
        for (var i = 6; i >= 0; i--) (today.subtract(Duration(days: i)), i)
      ],
      bySection: const {'عربيتي': 2},
      recent: const [('حروفي 1', null)],
      recentIds: const ['x'],
      unitsDone: const [('الوحدة الأولى', null)],
      badges: const [],
    );
    await _check(t, const ChildReportScreen(childId: 1), overrides: [
      childReportProvider(1).overrideWith((_) async => report),
    ]);
  });
}
