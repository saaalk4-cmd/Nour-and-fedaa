import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/email_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/large_text.dart';

void main() {
  setUpAll(loadAppFont);

  Future<void> show(WidgetTester t, String email, double width,
          [double growth = 1]) =>
      t.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(growth)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Align(
                alignment: Alignment.topRight,
                child: SizedBox(width: width, child: EmailLine(email)),
              ),
            ),
          ),
        ),
      ));

  testWidgets('an e-mail of any length is whole, and no name in it is broken',
      (t) async {
    for (final width in [150.0, 240.0, 400.0]) {
      for (final growth in [1.0, 2.0]) {
        await show(t, 'mohammed.abdelrahman2014@hotmail.com', width, growth);
        expect(spoiledText(t), isEmpty, reason: '$width × $growth');
        for (final part in find.byType(Text).evaluate()) {
          expect(t.getSize(find.byWidget(part.widget)).width, greaterThan(0));
        }
        expect(t.getSize(find.byType(EmailLine)).width, width);
      }
    }
  });

  testWidgets('a short one stays on one line, at the start of it', (t) async {
    await show(t, 'a@b.co', 240);
    expect(t.getSize(find.byType(EmailLine)).height, lessThan(40));
    final right = [
      for (final e in find.byType(Text).evaluate())
        t.getRect(find.byWidget(e.widget)).right
    ].reduce((a, b) => a > b ? a : b);
    expect(right, closeTo(800, 1));
  });

  testWidgets('it is spoken as one e-mail', (t) async {
    final handle = t.ensureSemantics();
    await show(t, 'nour@example.com', 240);
    expect(find.bySemanticsLabel('nour@example.com'), findsOneWidget);
    handle.dispose();
  });
}
