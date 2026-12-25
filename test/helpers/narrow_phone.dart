import 'package:buraq/core/widgets/tactile.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// أضيق هاتف: عرضه 320 وارتفاعه 568 (أو هاتف كُبّر عرض شاشته من إعداداته).
const narrowPhone = Size(320, 568);

/// لوحة آخر اللعبة [panel] على أضيق هاتف: نجومها الثلاث وأزرارها كلها ظاهرة، ولا
/// يغطي بعضها بعضًا. ثم ترجع الشاشة كما كانت.
Future<void> fitsNarrowPhone(WidgetTester t, String panel) async {
  final usual = t.view.physicalSize;
  t.view.physicalSize = narrowPhone * t.view.devicePixelRatio;
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(t.takeException(), isNull, reason: panel);
  final box = t.getRect(find.byKey(Key(panel)));
  expect(box.left >= 0 && box.right <= narrowPhone.width, isTrue,
      reason: '$panel $box');
  final buttons = find.descendant(
      of: find.byKey(Key(panel)), matching: find.byType(Tactile));
  expect(buttons, findsWidgets);
  // النجوم كما تُرى، لا المكان الذي أُعطي لها.
  final stars = t.getRect(find.descendant(
      of: find.byKey(const Key('stars_won')), matching: find.byType(Row)));
  expect(stars.width, greaterThan(60), reason: panel);
  expect(box.contains(stars.topLeft) && box.contains(stars.bottomRight), isTrue,
      reason: '$panel $box $stars');
  for (var i = 0; i < buttons.evaluate().length; i++) {
    final button = t.getRect(buttons.at(i));
    expect(box.contains(button.topLeft) && box.contains(button.bottomRight),
        isTrue,
        reason: '$panel $box $button');
    expect(button.overlaps(stars), isFalse, reason: '$panel $stars $button');
  }
  t.view.physicalSize = usual;
  await t.pump();
}
