import 'dart:io';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/memory_game.dart';
import 'package:buraq/features/play/memory_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/narrow_phone.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

Child _kid({int birthYear = 2020}) => Child(
    id: 8,
    nickname: 'مريم',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1);

void main() {
  group('memory round', () {
    test('every picture exists and appears exactly twice', () {
      for (final f in memoryFaces) {
        expect(File(memoryFaceAsset(f)).existsSync(), isTrue, reason: f);
      }
      for (final l in MemoryLevel.values) {
        final r = MemoryRound.deal(l);
        expect(r.cards.length, l.pairs * 2);
        for (final c in r.cards.toSet()) {
          expect(r.cards.where((x) => x == c).length, 2);
        }
      }
    });

    test('two different cards close again; two alike stay open', () {
      final r = MemoryRound.deal(MemoryLevel.easy, shuffle: false);
      // بلا خلط: الصور الثلاث ثم نفسها مرة ثانية.
      expect(r.flip(0), FlipResult.first);
      expect(r.flip(0), FlipResult.ignored);
      expect(r.flip(1), FlipResult.mismatch);
      expect(r.waiting, isTrue);
      expect(r.flip(2), FlipResult.ignored);
      r.hideOpen();
      expect(r.isUp(0), isFalse);
      expect(r.flip(0), FlipResult.first);
      expect(r.flip(3), FlipResult.match);
      expect(r.isUp(0) && r.isUp(3), isTrue);
      expect(r.flip(3), FlipResult.ignored);
      r.flip(1);
      r.flip(4);
      r.flip(2);
      expect(r.done, isFalse);
      r.flip(5);
      expect(r.done, isTrue);
      expect(r.moves, 4);
      expect(r.stars, 3);
    });

    test('stars follow the number of tries', () {
      expect(MemoryRound.starsFor(6, 6), 3);
      expect(MemoryRound.starsFor(9, 6), 3);
      expect(MemoryRound.starsFor(10, 6), 2);
      expect(MemoryRound.starsFor(14, 6), 2);
      expect(MemoryRound.starsFor(15, 6), 1);
    });

    test('the book keeps the best stars and ignores broken data', () {
      var b = const MemoryBook().record(MemoryLevel.easy, 2);
      b = b.record(MemoryLevel.easy, 1).record(MemoryLevel.hard, 3);
      final back = MemoryBook.decode(b.encode());
      expect(back.starsOf(MemoryLevel.easy), 2);
      expect(back.starsOf(MemoryLevel.hard), 3);
      expect(back.starsOf(MemoryLevel.medium), 0);
      expect(MemoryBook.decode('[').best, isEmpty);
      expect(MemoryBook.decode('{"s":{"easy":7,"hard":2}}').best,
          {MemoryLevel.hard: 2});
    });
  });

  group('memory screen', () {
    Future<_MemSettings> open(WidgetTester t, {Child? kid}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = kid ?? _kid();
      final s = _MemSettings();
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
        ],
        child: const MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl, child: MemoryGameScreen()),
        ),
      ));
      await t.pump(const Duration(milliseconds: 500));
      return s;
    }

    Future<void> tapCard(WidgetTester t, int i) async {
      await t.tap(find.byKey(Key('memory_card_$i')));
      await t.pump(const Duration(milliseconds: 400));
    }

    testWidgets('a 6-year-old plays six pairs, wins and keeps the stars',
        (t) async {
      final s = await open(t);
      expect(find.text('لعبة الذاكرة'), findsOneWidget);
      expect(find.byKey(const Key('memory_card_11')), findsOneWidget);
      expect(find.byKey(const Key('memory_card_12')), findsNothing);

      // زوج مختلف ينغلق بعد لحظة.
      await tapCard(t, 0);
      await tapCard(t, 1);
      expect(find.bySemanticsLabel('بطاقة مكشوفة'), findsNWidgets(2));
      await t.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('بطاقة مكشوفة'), findsNothing);

      for (var i = 0; i < 6; i++) {
        await tapCard(t, i);
        await tapCard(t, i + 6);
      }
      await t.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('memory_done')), findsOneWidget);
      expect(find.text('وجدت كل الأزواج!'), findsOneWidget);
      await fitsNarrowPhone(t, 'memory_done');
      expect(
          MemoryBook.decode(s.data[MemoryBook.key(8)])
              .starsOf(MemoryLevel.medium),
          3);

      await t.tap(find.byKey(const Key('memory_harder')));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('memory_card_15')), findsOneWidget);
      expect(find.byKey(const Key('memory_done')), findsNothing);
    });

    testWidgets('little ones start with three pairs and no words', (t) async {
      await open(t, kid: _kid(birthYear: 2023));
      expect(find.byKey(const Key('memory_card_5')), findsOneWidget);
      expect(find.byKey(const Key('memory_card_6')), findsNothing);
      expect(find.text('لعبة الذاكرة'), findsNothing);
      expect(find.byKey(const Key('memory_hint')), findsNothing);
    });
  });
}
