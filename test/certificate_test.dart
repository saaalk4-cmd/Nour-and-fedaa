import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/features/parent/certificate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('certificate shows the child, the unit and the date', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showCertificate(context,
                    nickname: 'يوسف',
                    unitTitle: 'صلاتي نوري',
                    bandLabel: 'الناشئة'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('يوسف'), findsOneWidget);
    expect(find.text('«صلاتي نوري»'), findsOneWidget);
    expect(find.textContaining('منهج الناشئة'), findsOneWidget);
    expect(find.byKey(const Key('share_certificate')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
