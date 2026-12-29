import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/lantern_note.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';

void main() {
  setUpAll(loadAppFont);

  Future<void> show(WidgetTester t, Size screen, {double text = 1}) async {
    t.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data:
              MediaQueryData(size: screen, textScaler: TextScaler.linear(text)),
          child: Scaffold(
            body: LanternNote('لم تصل السورة بعد',
                line: 'تحتاج إلى الإنترنت أول مرة فقط.',
                button: FilledButton(
                    onPressed: () {}, child: const Text('حاول مرة أخرى'))),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the note stands in the middle of its page', (t) async {
    await show(t, const Size(360, 640));
    final top = t.getTopLeft(find.byType(Image)).dy;
    final below = 640 - t.getBottomLeft(find.byType(FilledButton)).dy;
    expect(top, closeTo(below, 8));
    expect(find.byKey(const Key('more_below')), findsNothing);
  });

  testWidgets('a button below the end of a small screen is not missed',
      (t) async {
    await show(t, const Size(320, 420), text: 2);
    expect(t.getRect(find.byType(FilledButton)).bottom, greaterThan(420));
    await t.tap(find.byKey(const Key('more_below')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(t.getRect(find.byType(FilledButton)).bottom, lessThan(420));
  });
}
