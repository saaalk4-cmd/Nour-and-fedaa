import 'package:buraq/domain/co_play.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/co_play_card.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:buraq/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Lesson _lesson(String band, String section) => Lesson.fromJson({
      'id': 'r',
      'title': 'درس',
      'band': band,
      'section': section,
      'source_type': 'educational',
      'steps': [
        {'type': 'reward', 'stars': 3},
      ],
    });

Future<void> _show(WidgetTester t, Lesson l, {int sitting = 0}) async {
  await t.pumpWidget(ProviderScope(
    overrides: [
      lessonProvider('r').overrideWith((_) async => l),
      toddlerSittingProvider.overrideWith((_) => sitting),
    ],
    child: const MaterialApp(
      home: Directionality(
          textDirection: TextDirection.rtl, child: LessonScreen(lessonId: 'r')),
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('every toddler section has its own tip', () {
    for (final s in [
      't_adab',
      't_akhlaq',
      't_know',
      't_letters',
      't_listen',
      't_salah'
    ]) {
      expect(coPlayTip(s), isNot(coPlayTip(null)), reason: s);
    }
  });

  testWidgets('toddler lesson ends with a matching co-play idea', (t) async {
    await _show(t, _lesson('buraem', 't_letters'));
    expect(find.byKey(const Key('co_play_card')), findsOneWidget);
    expect(find.text(coPlayTip('t_letters')), findsOneWidget);
  });

  testWidgets('after three lessons in a sitting, suggest a calm ending',
      (t) async {
    await _show(t, _lesson('buraem', 't_adab'),
        sitting: toddlerLessonsPerSitting);
    expect(find.byKey(const Key('calm_ending')), findsOneWidget);
    expect(find.byKey(const Key('co_play_card')), findsNothing);
  });

  testWidgets('older children get no parent card', (t) async {
    await _show(t, _lesson('atfal', 'arabic'));
    expect(find.byKey(const Key('co_play_card')), findsNothing);
    expect(find.byKey(const Key('calm_ending')), findsNothing);
  });
}
