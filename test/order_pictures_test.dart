import 'helpers/emoji_finder.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _pics = ['🤲', '💧', '🙂', '💪', '💦', '🦶'];

const _wudu = {
  'type': 'order',
  'question': 'رتّب خطوات الوضوء',
  'items': [
    'غسل الكفين',
    'المضمضة والاستنشاق',
    'غسل الوجه',
    'غسل اليدين إلى المرفقين',
    'مسح الرأس',
    'غسل الرجلين'
  ],
  'pictures': _pics,
};

Future<void> _pump(WidgetTester t, Map<String, dynamic> json,
    {bool textFree = false, VoidCallback? onSolved, Size? size}) async {
  t.view.physicalSize = size ?? const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    child: MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: OrderStepView(
            step: LessonStep.fromJson(json),
            textFree: textFree,
            onSolved: onSolved ?? () {},
          ),
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  group('parsing', () {
    test('one picture per item, only for order steps', () {
      final s = LessonStep.fromJson(_wudu);
      expect(s.pictures, _pics);
      expect(LessonStep.fromJson(Map.of(_wudu)..remove('pictures')).pictures,
          isEmpty);
      expect(
          () => LessonStep.fromJson({
                ..._wudu,
                'pictures': ['🤲', '💧']
              }),
          throwsFormatException);
      expect(
          () => LessonStep.fromJson({
                'type': 'choose',
                'question': 'س',
                'options': ['أ', 'ب'],
                'pictures': ['🤲', '💧'],
              }),
          throwsFormatException);
      // ترتيب آيات من السورة ما ينفعش يبقى بصور.
      expect(
          () => LessonStep.fromJson({
                'type': 'order',
                'surah': 91,
                'count': 5,
                'pictures': ['🌅', '☀️'],
              }),
          throwsFormatException);
    });
  });

  testWidgets('picture cards: wrong card refused, right order solves',
      (t) async {
    var solved = 0;
    await _pump(t, _wudu, onSolved: () => solved++);
    expect(findEmoji('🤲'), findsOneWidget);
    expect(find.text('غسل اليدين إلى المرفقين'), findsOneWidget);
    // الخانات فاضية: الأرقام بس.
    expect(
        find.descendant(
            of: find.byKey(const Key('order_slot_0')),
            matching: findEmoji('🤲')),
        findsNothing);

    await t.tap(find.byKey(const Key('order_item_2')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order_item_2')), findsOneWidget);
    expect(find.byKey(const Key('game_done')), findsNothing);

    // البطاقات الباقية ما تتحركش لما واحدة تتحط في خانتها.
    final before = t.getTopLeft(find.byKey(const Key('order_item_3')));
    await t.tap(find.byKey(const Key('order_item_0')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order_item_0')), findsNothing);
    expect(t.getTopLeft(find.byKey(const Key('order_item_3'))), before);
    expect(
        find.descendant(
            of: find.byKey(const Key('order_slot_0')),
            matching: findEmoji('🤲')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('order_slot_0')),
            matching: find.text('غسل الكفين')),
        findsOneWidget);

    for (var i = 1; i < 6; i++) {
      await t.tap(find.byKey(Key('order_item_$i')));
      await t.pumpAndSettle();
    }
    expect(solved, 1);
    expect(find.byKey(const Key('game_done')), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      expect(
          find.descendant(
              of: find.byKey(Key('order_slot_$i')),
              matching: findEmoji(_pics[i])),
          findsOneWidget);
    }
  });

  testWidgets('little ones see pictures only, no words', (t) async {
    await _pump(t, _wudu, textFree: true);
    expect(findEmoji('🦶'), findsOneWidget);
    expect(find.text('غسل الرجلين'), findsNothing);
    expect(find.text('رتّب خطوات الوضوء'), findsNothing);
    await t.tap(find.byKey(const Key('order_item_0')));
    await t.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byKey(const Key('order_slot_0')),
            matching: findEmoji('🤲')),
        findsOneWidget);
  });

  testWidgets('three cards a row fit a small phone and a tablet', (t) async {
    for (final size in const [Size(640, 1136), Size(2048, 2732)]) {
      await _pump(t, _wudu, size: size);
      final a = t.getRect(find.byKey(const Key('order_item_0')));
      final b = t.getRect(find.byKey(const Key('order_item_1')));
      final d = t.getRect(find.byKey(const Key('order_item_3')));
      expect(a.top, b.top, reason: '$size');
      expect(d.top, greaterThan(a.bottom), reason: '$size');
      // من اليمين للشمال.
      expect(a.left, greaterThan(b.left), reason: '$size');
      expect(t.takeException(), isNull);
    }
  });
}
