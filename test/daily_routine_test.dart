import 'dart:io';

import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/home/daily_routine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('every routine lesson exists, is a toddler lesson and approved', () {
    for (final id in dailyRoutineIds) {
      final l = Lesson.fromJsonString(
          File('assets/content/lessons/$id.json').readAsStringSync());
      expect(l.band.name, 'buraem', reason: id);
      expect(l.contentVerified, isTrue, reason: id);
      expect(l.icon, isNotNull, reason: id);
    }
  });

  testWidgets('only approved lessons appear, in day order, and open on tap',
      (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    Lesson make(String id, bool ok) => Lesson.fromJson({
          'id': id,
          'title': id,
          'icon': '⭐',
          'band': 'buraem',
          'source_type': 'educational',
          'content_verified': ok,
          'steps': [
            {'type': 'listen'}
          ],
        });
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: DailyRoutineStrip())),
      GoRoute(
          path: '/lesson/:id',
          builder: (_, s) => Text('lesson ${s.pathParameters['id']}')),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        lessonProvider
            .overrideWith((_, id) async => make(id, id != 't_adab_food')),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('routine_3')), findsOneWidget);
    expect(find.byKey(const Key('routine_4')), findsNothing);
    expect(find.bySemanticsLabel('t_adab_food'), findsNothing);
    await t.tap(find.byKey(const Key('routine_0')));
    await t.pumpAndSettle();
    expect(find.text('lesson t_adab_greet'), findsOneWidget);
  });
}
