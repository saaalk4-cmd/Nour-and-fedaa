import 'package:buraq/core/widgets/parent_gate.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_pin.dart';

const _source = 'https://sunnah.com/bukhari:6224';

class _Settings extends SettingsRepository {
  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';
  @override
  Future<Duration> pinWait() async => Duration.zero;
}

/// يلمس «المصدر» ويكتب الرمز، ويعيد الروابط التي وصلت إلى متصفح الهاتف.
Future<List<String>> _openSource(WidgetTester t,
    {String pin = '1234', bool browser = true, bool alone = false}) async {
  final opened = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
    // هكذا يرد أندرويد حين لا متصفح على الهاتف.
    if (!browser) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    opened.add((c.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() =>
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  await t.pumpWidget(ProviderScope(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(_Settings()),
      screenPinProvider.overrideWithValue(FakeScreenPin()..alone = alone),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => openExternalForParent(context, ref, _source),
            child: const Text('المصدر'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('المصدر'));
  await t.pumpAndSettle();
  for (final d in pin.split('')) {
    await t.tap(
        find.descendant(of: find.byType(PinEntry), matching: find.text(d)));
    await t.pump();
  }
  await t.pumpAndSettle();
  return opened;
}

void main() {
  final noBrowser = find.text('لا يوجد على هذا الهاتف متصفح يفتح المصدر');

  testWidgets('the parent opens a source with the PIN', (t) async {
    expect(await _openSource(t), [_source]);
    expect(noBrowser, findsNothing);
  });

  testWidgets('the phone is taken back from the child first', (t) async {
    expect(await _openSource(t, alone: true), isEmpty);
    expect(find.text('استعِد الهاتف من طفلك أولًا، من لوحة ولي الأمر'),
        findsOneWidget);
  });

  testWidgets('a wrong PIN opens nothing', (t) async {
    expect(await _openSource(t, pin: '9999'), isEmpty);
    expect(find.text('الرمز غير صحيح'), findsOneWidget);
  });

  testWidgets('a phone without a browser says so', (t) async {
    await _openSource(t, browser: false);
    expect(t.takeException(), isNull);
    expect(noBrowser, findsOneWidget);
  });
}
