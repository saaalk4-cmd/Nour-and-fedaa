import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/phone_bars.dart';
import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';
import 'helpers/whole_app.dart';

/// ما يطلبه التطبيق من أندرويد لشريطي الهاتف. ووضوح الساعة والأزرار على كل صفحة في
/// `contrast_test.dart`.
void main() {
  useWholeApp();

  Future<void> open(WidgetTester t, double buttons) async {
    t.view.padding =
        t.view.viewPadding = FakeViewPadding(top: 40, bottom: buttons);
    await openApp(t, 9, DateTime(2026, 12, 6, 10),
        screen: const Size(360, 760), shows: find.byType(HomeScreen));
  }

  /// كم من الضوء في منتصف الشاشة فوق أسفلها بهذا القدر.
  Future<double Function(double up)> foot(WidgetTester t) async {
    final seen = await photo(t);
    final tall = t.view.physicalSize.height;
    return (up) =>
        seen[((tall - up) * 2).round() * seen.width + seen.width ~/ 2]
            .computeLuminance();
  }

  testWidgets('the app takes the whole screen, from edge to edge', (t) async {
    final asked = <Object?>[];
    final phone = TestDefaultBinaryMessengerBinding.instance;
    phone.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
        asked.add(call.arguments);
      }
      return null;
    });
    addTearDown(() => phone.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await open(t, 48);
    await goTo(t, '/hifz');
    await closeApp(t);
    expect(asked, ['SystemUiMode.edgeToEdge']);
  });

  // (ارتفاع ما في أسفل الشاشة، ما وراءه على صفحة كريمية، وعلى سماء الليل)
  for (final (name, height, light, night) in [
    // قبل أندرويد 10 الأزرار تحت التطبيق لا فوقه.
    ('an old phone', 0.0, 1.0, 1.0),
    ('a phone with gestures', 24.0, 0.0, 0.0),
    // السماء تغيب بنفسها وراء الأزرار، والكريمي شريط من أندرويد.
    ('a phone with three buttons', 48.0, 0.8, 0.0),
  ]) {
    testWidgets('$name shows its buttons on the colour of the page', (t) async {
      await open(t, height);
      await goTo(t, '/parent/about');
      final cream = SystemChrome.latestStyle!;
      await goTo(t, '/hifz');
      final sky = SystemChrome.latestStyle!;
      await closeApp(t);

      expect(cream.systemNavigationBarColor,
          AppColors.cream.withValues(alpha: light));
      expect(cream.systemNavigationBarIconBrightness, Brightness.dark);
      expect(cream.statusBarIconBrightness, Brightness.dark);
      expect(cream.systemNavigationBarContrastEnforced, isTrue);
      expect(sky.systemNavigationBarColor,
          NightSky.gradient.colors.last.withValues(alpha: night));
      expect(sky.systemNavigationBarIconBrightness, Brightness.light);
      expect(sky.statusBarIconBrightness, Brightness.light);
      // وإلا وضع أندرويد 15 شريطًا كريميًا على سماء الليل.
      expect(sky.systemNavigationBarContrastEnforced, isFalse);
    });
  }

  // الواجهة تُكبَّر على التابلت، والأزرار لا تكبر معها.
  for (final (name, size) in [
    ('a phone', const Size(360, 760)),
    ('a tablet', const Size(1000, 1400)),
  ]) {
    testWidgets('on $name the page hides behind the buttons only', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.view.viewPadding = const FakeViewPadding(bottom: 48);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        builder: (_, page) => PhoneWidth(child: page!),
        home: const PhoneBars(
            on: Colors.black, child: ColoredBox(color: Colors.white)),
      ));
      await t.pumpAndSettle();
      final light = await foot(t);
      expect(light(4), lessThan(0.01));
      expect(light(40), lessThan(0.01));
      expect(light(48 + 30), 1);
    });
  }

  // يبدّل صاحب الهاتف بين الإيماءات والأزرار من إعداداته، والصفحة مفتوحة.
  testWidgets('buttons that come while a page is open have their place too',
      (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    t.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      builder: (_, page) => EdgeToEdge(child: page!),
      home: const PhoneBars(
          on: Colors.black, child: ColoredBox(color: Colors.white)),
    ));
    await t.pumpAndSettle();
    expect((await foot(t))(4), 1);

    t.view.viewPadding = const FakeViewPadding(bottom: 48);
    await t.pumpAndSettle();
    expect((await foot(t))(4), lessThan(0.01));

    t.view.viewPadding = const FakeViewPadding(bottom: 24);
    await t.pumpAndSettle();
    expect((await foot(t))(4), 1);
  });
}
