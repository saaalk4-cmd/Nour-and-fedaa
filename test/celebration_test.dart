import 'package:buraq/core/widgets/celebration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('confetti plays once over the child, then disappears', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: ConfettiBurst(
            child: Text('done', textDirection: TextDirection.rtl))));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('confetti')), findsOneWidget);
    expect(find.text('done'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('confetti')), findsNothing);
  });

  testWidgets('no confetti when the device asks to reduce motion', (t) async {
    await t.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: MaterialApp(home: ConfettiBurst(child: SizedBox())),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('confetti')), findsNothing);
  });

  testWidgets('pop-in ends at full size', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Center(child: PopIn(delayMs: 100, child: Text('⭐')))));
    await t.pumpAndSettle();
    final tr = t.widget<Transform>(find
        .ancestor(of: find.text('⭐'), matching: find.byType(Transform))
        .first);
    expect(tr.transform.getMaxScaleOnAxis(), closeTo(1, 0.01));
  });
}
