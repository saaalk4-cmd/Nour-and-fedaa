import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/domain/streak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 27, 18);
  DateTime d(int day, [int h = 10]) => DateTime(2026, 11, day, h);

  test('streak counts consecutive days ending today', () {
    expect(streakDays([d(27), d(26), d(25)], now), 3);
  });

  test('one missed day is forgiven, and does not count', () {
    expect(streakDays([d(27), d(26), d(25), d(23)], now), 4);
  });

  test('a second missed day within the week breaks the streak', () {
    expect(streakDays([d(27), d(25), d(23), d(22)], now), 2);
  });

  test('another grace day is allowed after seven counted days', () {
    final days = [
      27,
      26,
      25,
      24,
      23,
      22,
      21,
      19,
      18,
      17,
      16,
      15,
      14,
      13,
      11,
      10
    ];
    // 20 و12 غياب: الأول بعد 7 أيام، والثاني بعد 7 أخرى.
    expect(streakDays([for (final x in days) d(x)], now), 16);
  });

  test('a missed day before any lesson is not forgiven', () {
    expect(streakDays([d(25), d(24)], now), 0);
  });

  test('no lesson yet today keeps yesterday\'s streak alive', () {
    expect(streakDays([d(26), d(25)], now), 2);
  });

  test('a gap of two days resets the streak', () {
    expect(streakDays([d(24), d(23)], now), 0);
    expect(streakDays([], now), 0);
  });

  test('several lessons on one day count once for the streak, all for today',
      () {
    final c = [d(27, 9), d(27, 15), d(26)];
    expect(streakDays(c, now), 2);
    expect(lessonsOn(c, now), 2);
  });

  testWidgets('tablet: content is centered at phone width', (t) async {
    t.view.physicalSize = const Size(1600, 2400);
    t.view.devicePixelRatio = 2.0; // 800x1200 منطقي
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
      home: PhoneWidth(child: SizedBox.expand(key: Key('content'))),
    ));
    expect(t.getSize(find.byKey(const Key('content'))).width, 600);
  });

  testWidgets('phone: content uses the full width', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
      home: PhoneWidth(child: SizedBox.expand(key: Key('content'))),
    ));
    expect(t.getSize(find.byKey(const Key('content'))).width,
        closeTo(1080 / 2.75, 0.5));
  });
}
