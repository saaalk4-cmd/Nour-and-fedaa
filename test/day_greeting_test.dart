import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Image _mascotImage(WidgetTester t) =>
    t.widget<Image>(find.byKey(const Key('mascot')));

String _asset(Image i) => (i.image as AssetImage).assetName;

void main() {
  tearDown(() => DayPart.clock = () => DateTime(2026, 12, 5, 9));

  test('day parts follow the clock', () {
    DayPart at(int h) => DayPart.of(DateTime(2026, 12, 5, h));
    expect(at(4), DayPart.morning);
    expect(at(11), DayPart.morning);
    expect(at(12), DayPart.noon);
    expect(at(16), DayPart.noon);
    expect(at(17), DayPart.evening);
    expect(at(19), DayPart.evening);
    expect(at(20), DayPart.night);
    expect(at(0), DayPart.night);
    expect(at(3), DayPart.night);
  });

  Future<void> pump(WidgetTester t) => t.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Column(children: [
              GreetingMascot(part: DayPart.now),
              const DayGreetingLine(),
            ]),
          ),
        ),
      ));

  testWidgets('morning: the lantern waves and says good morning', (t) async {
    DayPart.clock = () => DateTime(2026, 12, 5, 8);
    await pump(t);
    expect(_asset(_mascotImage(t)), MascotPose.wave.asset);
    expect(find.text(DayPart.morning.line), findsOneWidget);
  });

  testWidgets('night: the lantern sleeps and wakes up when tapped', (t) async {
    DayPart.clock = () => DateTime(2026, 12, 5, 22);
    await pump(t);
    expect(_asset(_mascotImage(t)), MascotPose.sleep.asset);
    expect(find.text(DayPart.night.line), findsOneWidget);
    await t.tap(find.byKey(const Key('mascot_tap')));
    await t.pump();
    expect(_asset(_mascotImage(t)), MascotPose.wave.asset);
  });
}
