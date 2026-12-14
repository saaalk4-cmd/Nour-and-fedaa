import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// كل ما يعلن لقارئ الشاشة أنه «زر» يجب أن يقبل النقر منه أيضًا.
///
/// `Semantics(excludeSemantics: true)` يحذف نقرة الودجت الذي بداخله، فإن لم
/// يُعِدها في `onTap` يسمع الطفل «زر» ولا يستطيع تفعيله بالنقر المزدوج.
const AccessibilityGuideline buttonsTappableGuideline = _ButtonsTappable();

class _ButtonsTappable extends AccessibilityGuideline {
  const _ButtonsTappable();

  @override
  String get description => 'Buttons expose a tap action';

  @override
  FutureOr<Evaluation> evaluate(WidgetTester tester) {
    var result = const Evaluation.pass();
    for (final view in tester.binding.renderViews) {
      result += _traverse(view.owner!.semanticsOwner!.rootSemanticsNode!);
    }
    return result;
  }

  Evaluation _traverse(SemanticsNode node) {
    var result = const Evaluation.pass();
    node.visitChildren((child) {
      result += _traverse(child);
      return true;
    });
    if (node.isMergedIntoParent ||
        node.isInvisible ||
        node.flagsCollection.isHidden) {
      return result;
    }
    final data = node.getSemanticsData();
    // الزر المعطّل (مثل «امسح» قبل أي رسم) لا يُنتظر منه نقر.
    if (data.flagsCollection.isEnabled == Tristate.isFalse) return result;
    if (data.flagsCollection.isButton &&
        !data.hasAction(SemanticsAction.tap) &&
        !data.hasAction(SemanticsAction.longPress)) {
      result += Evaluation.fail(
          '$node: a button without a tap action ("${data.label}").\n');
    }
    return result;
  }
}
