import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/features/parent/certificate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/emoji_finder.dart';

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

  testWidgets('a level certificate says the child finished a whole level',
      (t) async {
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: CertificateCard(
                  nickname: 'مريم',
                  unitTitle: 'أطفال 1',
                  bandLabel: 'الأطفال',
                  date: DateTime(2027, 1, 5),
                  kind: CertificateKind.level),
            ),
          ),
        ),
      ),
    ));
    expect(find.text('بإتمام مستوى'), findsOneWidget);
    expect(find.text('«أطفال 1»'), findsOneWidget);
    expect(findEmoji('🎓'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
