import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/core/widgets/parent_gate.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/large_text.dart';

class _OnePin extends SettingsRepository {
  Duration wait = Duration.zero;
  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';
  @override
  Future<Duration> pinWait() async => wait;
}

void main() {
  setUpAll(loadAppFont);

  Future<void> pump(WidgetTester t, ValueChanged<String> onDone,
      {String? error}) async {
    await t.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: PinEntry(onCompleted: onDone, error: error)),
      ),
    ));
  }

  testWidgets('calls onCompleted with the 4 digits typed', (t) async {
    String? got;
    await pump(t, (p) => got = p);
    for (final d in ['1', '2', '3', '4']) {
      await t.tap(find.byKey(ValueKey('key_$d')));
      await t.pump();
    }
    await t.pump();
    expect(got, '1234');
  });

  testWidgets('backspace removes the last digit', (t) async {
    String? got;
    await pump(t, (p) => got = p);
    await t.tap(find.byKey(const ValueKey('key_9')));
    await t.tap(find.byKey(const ValueKey('key_back')));
    for (final d in ['1', '2', '3', '4']) {
      await t.tap(find.byKey(ValueKey('key_$d')));
      await t.pump();
    }
    await t.pump();
    expect(got, '1234');
  });

  testWidgets('keypad shows English digits and runs right to left', (t) async {
    await pump(t, (_) {});
    expect(find.text('5'), findsOneWidget);
    expect(find.text('٥'), findsNothing);
    // ١ على اليمين و٣ على الشمال.
    expect(t.getCenter(find.text('1')).dx,
        greaterThan(t.getCenter(find.text('3')).dx));
  });

  testWidgets('shows an error message when given', (t) async {
    await pump(t, (_) {}, error: 'الرمز غير صحيح');
    expect(find.text('الرمز غير صحيح'), findsOneWidget);
  });

  for (final (size, font) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(360, 640), 1.0),
    (Size(360, 640), 1.3),
    (Size(360, 640), 2.0),
    (Size(411, 890), 1.0),
    (Size(800, 1280), 1.0),
  ]) {
    testWidgets(
        'the window that asks for it shows the whole keypad on '
        '${size.width}×${size.height}, text ×$font', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      // شريطا الهاتف: الساعة فوق، والأزرار الثلاثة تحت.
      t.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(t.view.reset);
      Future<bool>? answer;
      final settings = _OnePin();
      await t.pumpWidget(ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (c, page) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
                textScaler:
                    AppTextScaler(TextScaler.linear(font), larger: false)),
            child:
                Directionality(textDirection: TextDirection.rtl, child: page!),
          ),
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => answer = askParentPin(context, ref,
                  reason: 'هل سمعت سورة المطففين من طفلك غيبًا؟ '
                      'اكتب رمزك لتضع ختم الحفظ.'),
              child: const Text('افتح'),
            ),
          ),
        ),
      ));

      Future<void> open() async {
        await t.tap(find.text('افتح'));
        await t.pumpAndSettle();
      }

      Future<void> type(String pin) async {
        for (final d in pin.split('')) {
          await t.tap(find.byKey(ValueKey('key_$d')));
          await t.pump();
        }
        await t.pumpAndSettle();
      }

      void whole() {
        final seen = const EdgeInsets.only(top: 24, bottom: 48)
            .deflateRect(Offset.zero & size);
        for (final key in [
          for (var d = 0; d < 10; d++) 'key_$d',
          'key_back',
          'key_cancel',
        ]) {
          final it = find.byKey(ValueKey(key));
          expect(it.hitTestable(), findsOneWidget, reason: key);
          final at = t.getRect(it);
          expect(seen.expandToInclude(at), seen, reason: key);
          expect(at.shortestSide, greaterThanOrEqualTo(48), reason: key);
        }
        // والكلام فوقها له مكان سطرين على الأقل، ويظهر كله بالخط المعتاد.
        final words = t
            .state<ScrollableState>(find.descendant(
                of: find.byType(Dialog), matching: find.byType(Scrollable)))
            .position;
        expect(words.viewportDimension, greaterThan(70));
        if (font <= 1.3) expect(words.maxScrollExtent, 0);
        expect(spoiledText(t), isEmpty);
        expect(t.takeException(), isNull);
      }

      await open();
      whole();
      await type('9999');
      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      whole();

      // محاولات كثيرة: المفاتيح تنتظر، ثم تعود.
      settings.wait = const Duration(minutes: 5);
      await type('9999');
      expect(find.text('انتظر 5:00 ثم حاول'), findsOneWidget);
      whole();
      await type('1234');
      expect(find.byType(PinEntry), findsOneWidget);
      settings.wait = const Duration(seconds: 7);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.text('انتظر 0:07 ثم حاول'), findsOneWidget);
      settings.wait = Duration.zero;
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.textContaining('ثم حاول'), findsNothing);
      await type('1234');
      expect(await answer, isTrue);

      await open();
      await t.tap(find.text('إلغاء'));
      await t.pumpAndSettle();
      expect(await answer, isFalse);
    });
  }
}
