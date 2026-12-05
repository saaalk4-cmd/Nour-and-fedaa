import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester t, Widget w) async {
  await t.pumpWidget(ProviderScope(
    child: MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: w),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  group('parsing', () {
    test('match needs two pairs', () {
      expect(
          () => LessonStep.fromJson({
                'type': 'match',
                'pairs': [
                  ['🦆', 'ب']
                ]
              }),
          throwsFormatException);
      final s = LessonStep.fromJson({
        'type': 'match',
        'pairs': [
          ['🦆', 'ب'],
          ['🍎', 'ت']
        ]
      });
      expect(s.pairs, [('🦆', 'ب'), ('🍎', 'ت')]);
    });

    test('order takes items or a surah with a count', () {
      expect(
          () => LessonStep.fromJson({
                'type': 'order',
                'items': ['أ']
              }),
          throwsFormatException);
      expect(
          LessonStep.fromJson({'type': 'order', 'surah': 112, 'count': 4})
              .count,
          4);
      expect(
          () =>
              LessonStep.fromJson({'type': 'order', 'surah': 200, 'count': 4}),
          throwsFormatException);
    });

    test('memory needs two cards', () {
      expect(
          () => LessonStep.fromJson({
                'type': 'memory',
                'cards': ['🕌']
              }),
          throwsFormatException);
    });
  });

  testWidgets('match: a wrong pair is refused, right pairs solve it',
      (t) async {
    var solved = 0;
    await _pump(
        t,
        MatchStepView(
          step: LessonStep.fromJson({
            'type': 'match',
            'pairs': [
              ['🦆', 'بطة'],
              ['🍎', 'تفاحة']
            ]
          }),
          textFree: false,
          onSolved: () => solved++,
        ));
    await t.tap(find.byKey(const Key('match_a_0')));
    await t.tap(find.byKey(const Key('match_b_1')));
    await t.pumpAndSettle();
    expect(solved, 0);
    await t.tap(find.byKey(const Key('match_b_0')));
    await t.tap(find.byKey(const Key('match_a_1')));
    await t.tap(find.byKey(const Key('match_b_1')));
    await t.pumpAndSettle();
    expect(solved, 1);
    expect(find.byKey(const Key('game_done')), findsOneWidget);
  });

  testWidgets('order: only the next item is accepted', (t) async {
    var solved = 0;
    await _pump(
        t,
        OrderStepView(
          step: LessonStep.fromJson({
            'type': 'order',
            'items': ['النية', 'غسل الكفين', 'المضمضة']
          }),
          textFree: false,
          onSolved: () => solved++,
        ));
    await t.tap(find.byKey(const Key('order_item_1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order_item_1')), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(Key('order_item_$i')));
      await t.pumpAndSettle();
    }
    expect(solved, 1);
    expect(find.byKey(const Key('order_item_0')), findsNothing);
  });

  testWidgets('memory: mismatches flip back, matches stay', (t) async {
    var solved = 0;
    MemoryStepView.flipBack = const Duration(milliseconds: 10);
    // بلا خلط: [🕌, 📖, 🕌, 📖]
    await _pump(
        t,
        MemoryStepView(
          step: LessonStep.fromJson({
            'type': 'memory',
            'cards': ['🕌', '📖']
          }),
          onSolved: () => solved++,
        ));
    expect(find.text('🕌'), findsNothing);
    await t.tap(find.byKey(const Key('memory_0')));
    await t.tap(find.byKey(const Key('memory_1')));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 50));
    await t.pumpAndSettle();
    expect(find.text('🕌'), findsNothing);
    for (final k in [0, 2, 1, 3]) {
      await t.tap(find.byKey(Key('memory_$k')));
      await t.pumpAndSettle();
    }
    expect(solved, 1);
    expect(find.text('🕌'), findsNWidgets(2));
  });
}
