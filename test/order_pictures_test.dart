import 'dart:math';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/emoji_finder.dart';
import 'helpers/large_text.dart';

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
    {bool textFree = false,
    VoidCallback? onSolved,
    Size size = const Size(360, 780),
    double font = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (c, page) => MediaQuery(
        data: MediaQuery.of(c).copyWith(
            textScaler: AppTextScaler(TextScaler.linear(font), larger: false)),
        child: Directionality(textDirection: TextDirection.rtl, child: page!),
      ),
      home: Scaffold(
        body: OrderStepView(
          step: LessonStep.fromJson(json),
          textFree: textFree,
          onSolved: onSolved ?? () {},
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFont);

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
    for (final size in const [Size(320, 568), Size(1024, 1366)]) {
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

  // الشاشة تحت شريط الدرس وعلامة تقدّمه.
  const small = Size(360, 500);

  for (final (font, least) in [(1.0, 14.0), (1.3, 17.0), (2.0, 24.0)]) {
    testWidgets('every name is whole on a small phone, its text ×$font',
        (t) async {
      await _pump(t, _wudu, size: small, font: font);
      final names = _wudu['items']! as List<String>;
      void readable(String when) {
        expect(spoiledText(t), isEmpty, reason: when);
        final sizes = textSizes(t);
        final shown = {for (final n in names) sizes[n]?.toStringAsFixed(2)};
        expect(shown, hasLength(1), reason: '$when: $shown');
        expect(names.map((n) => sizes[n] ?? 0).reduce(min),
            greaterThanOrEqualTo(least),
            reason: when);
      }

      readable('before');
      for (var i = 0; i < 6; i++) {
        final item = find.byKey(Key('order_item_$i'));
        await t.ensureVisible(item);
        await t.pump();
        await t.tap(item);
        await t.pumpAndSettle();
        // ما رُتّب بقيت صورته في خانته، وقارئ الشاشة يقول ما هو.
        final slot = find.byKey(Key('order_slot_$i'));
        expect(find.descendant(of: slot, matching: findEmoji(_pics[i])),
            findsOneWidget);
        expect(
            find.descendant(
                of: slot, matching: find.bySemanticsLabel(names[i])),
            findsOneWidget);
      }
      // وفي الآخر الخطوات كلها بأسمائها، بترتيبها.
      readable('after');
      for (final (i, name) in names.indexed) {
        expect(
            find.descendant(
                of: find.byKey(Key('order_slot_$i')),
                matching: find.text(name)),
            findsOneWidget);
      }
    });
  }

  testWidgets('placing a card moves nothing under the finger, big text or not',
      (t) async {
    for (final font in [1.0, 2.0]) {
      await _pump(t, _wudu, size: small, font: font);
      final before = t.getTopLeft(find.byKey(const Key('order_item_1')));
      await t.tap(find.byKey(const Key('order_item_0')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('order_item_0')), findsNothing);
      expect(t.getTopLeft(find.byKey(const Key('order_item_1'))), before,
          reason: '×$font');
      await t.pumpWidget(const SizedBox());
    }
  });
}
