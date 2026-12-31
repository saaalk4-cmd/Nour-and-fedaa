import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/said.dart';
import 'package:buraq/features/parent/certificate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:buraq/data/providers.dart';

import 'helpers/emoji_finder.dart';
import 'helpers/full_disk.dart';
import 'helpers/shared_picture.dart';
import 'helpers/fake_pin.dart';

/// هاتف لا يُمسك بالتطبيق إلا حين يُسلَّم للطفل.
var _phone = FakeScreenPin();

void main() {
  setUp(() => _phone = FakeScreenPin());

  testWidgets('certificate shows the child, the unit and the date', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
        overrides: [screenPinProvider.overrideWithValue(_phone)],
        child: MaterialApp(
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
        )));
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
    await t.pumpWidget(ProviderScope(
        overrides: [screenPinProvider.overrideWithValue(_phone)],
        child: MaterialApp(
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
        )));
    expect(find.text('بإتمام مستوى'), findsOneWidget);
    expect(find.text('«أطفال 1»'), findsOneWidget);
    expect(findEmoji('🎓'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final kind in CertificateKind.values) {
    testWidgets('the ${kind.name} certificate goes out sharp, without holes',
        (t) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
          overrides: [screenPinProvider.overrideWithValue(_phone)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showCertificate(context,
                      nickname: 'يوسف', unitTitle: 'الإخلاص', kind: kind),
                  child: const Text('open'),
                ),
              ),
            ),
          )));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final sent =
          await pictureSharedBy(t, find.byKey(const Key('share_certificate')));
      expect(sent.text, kind.message('يوسف', 'الإخلاص'));
      // بعرض شاشة الهاتف الذي يستقبلها، وأطول من عرضها.
      expect(sent.width, greaterThanOrEqualTo(1080));
      expect(sent.height, greaterThan(sent.width));
      expect(sent.seeThroughCorner, isFalse);
    });
  }

  testWidgets('a phone that is with the child is taken back first', (t) async {
    _phone.alone = true;
    await t.pumpWidget(ProviderScope(
      overrides: [screenPinProvider.overrideWithValue(_phone)],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCertificate(context,
                  nickname: 'يوسف',
                  unitTitle: 'براعم',
                  kind: CertificateKind.level),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('share_certificate')));
    await t.pump(const Duration(seconds: 1));
    expect(
        find.descendant(
            of: find.byType(AlertDialog),
            matching:
                find.text('استعِد الهاتف من طفلك أولًا، من لوحة ولي الأمر')),
        findsOneWidget);
  });

  testWidgets('a phone with no room for the picture says so', (t) async {
    final folder = Directory.systemTemp.createTempSync('buraq_share');
    final messenger = t.binding.defaultBinaryMessenger;
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(paths, (_) async => folder.path);
    addTearDown(() {
      IOOverrides.global = null;
      messenger.setMockMethodCallHandler(paths, null);
      folder.deleteSync(recursive: true);
    });
    await t.pumpWidget(ProviderScope(
        overrides: [screenPinProvider.overrideWithValue(_phone)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showCertificate(context,
                    nickname: 'يوسف',
                    unitTitle: 'براعم',
                    kind: CertificateKind.level),
                child: const Text('open'),
              ),
            ),
          ),
        )));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    IOOverrides.global = FullDisk();
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('share_certificate')));
      for (var i = 0; i < 200 && !t.any(find.byType(Said)); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    // في النافذة نفسها، لا على الصفحة المعتمة خلفها.
    expect(
        find.descendant(
            of: find.byType(AlertDialog),
            matching: find.textContaining('لا مكان للصورة على الهاتف')),
        findsOneWidget);
  });

  testWidgets('sent the moment it opens, it still has its pictures', (t) async {
    imageCache
      ..clear()
      ..clearLiveImages();
    await t.pumpWidget(ProviderScope(
        overrides: [screenPinProvider.overrideWithValue(_phone)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showCertificate(context,
                    nickname: 'يوسف',
                    unitTitle: 'براعم',
                    kind: CertificateKind.level),
                child: const Text('open'),
              ),
            ),
          ),
        )));
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    final share = find.byKey(const Key('share_certificate'));
    // الفانوس والوسام لم يُقرآ من ملفيهما بعد.
    final atOnce = await pictureSharedBy(t, share);
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate().toList()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pumpAndSettle();
    }
    final later = await pictureSharedBy(t, share);
    expect(atOnce.looksLike(later), isTrue);
  });
}
