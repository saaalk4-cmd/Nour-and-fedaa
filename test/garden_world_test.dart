import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/features/home/garden_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/emoji_finder.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

Child _kid({int stars = 7, int birthYear = 2020}) => Child(
    id: 4,
    nickname: 'سلمى',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1,
    stars: stars);

GardenItem _item(String id) => gardenItemById(id)!;

void main() {
  group('garden world', () {
    test('every shop item is unique, priced from cheap to dear and drawn', () {
      expect(gardenShop.map((i) => i.id).toSet(), hasLength(gardenShop.length));
      for (var k = 0; k < gardenShop.length; k++) {
        final i = gardenShop[k];
        expect(i.price, greaterThan(0), reason: i.id);
        if (k > 0) {
          expect(i.price, greaterThanOrEqualTo(gardenShop[k - 1].price));
        }
        expect(File(i.asset).existsSync(), isTrue, reason: i.asset);
      }
      expect(File('assets/brand/garden/lawn.webp').existsSync(), isTrue);
    });

    test('the wallet is what was earned minus the garden, never negative', () {
      const w = GardenWorld(items: [
        PlacedItem('palm', 0.5, 0.6),
        PlacedItem('bush', 0.3, 0.8),
      ]);
      expect(w.spent, 10);
      expect(w.wallet(12), 2);
      expect(w.wallet(4), 0);
    });

    test('buying spends stars and plants the item; too few stars buys nothing',
        () {
      final tulips = _item('tulips');
      final w = const GardenWorld().buy(tulips, 4);
      expect(w.items.single.id, 'tulips');
      expect(w.wallet(4), 1);
      expect(w.canBuy(tulips, 4), isFalse);
      expect(identical(w.buy(tulips, 4), w), isTrue);
    });

    test('a full garden buys nothing even with many stars', () {
      final full = GardenWorld(items: [
        for (var k = 0; k < GardenWorld.maxItems; k++)
          const PlacedItem('bush', 0.5, 0.6),
      ]);
      expect(full.full, isTrue);
      expect(full.canBuy(_item('bush'), 9999), isFalse);
    });

    test('the first item lands mid-lawn and the next ones spread out', () {
      var w = const GardenWorld();
      for (var k = 0; k < 12; k++) {
        w = w.buy(_item('bush'), 1000);
      }
      expect(w.items.first.x, closeTo(0.5, 1e-9));
      expect(w.items.first.y, closeTo(0.62, 1e-9));
      expect({for (final p in w.items) (p.x, p.y)}, hasLength(12));
      for (final p in w.items) {
        expect(p.x, inInclusiveRange(GardenWorld.minX, GardenWorld.maxX));
        expect(p.y, inInclusiveRange(GardenWorld.minY, GardenWorld.maxY));
      }
    });

    test('moving keeps the item on the lawn', () {
      const w = GardenWorld(items: [PlacedItem('bench', 0.5, 0.6)]);
      final moved = w.move(0, 0.3, 0.7).items.single;
      expect((moved.x, moved.y), (0.3, 0.7));
      final out = w.move(0, -2, 5).items.single;
      expect((out.x, out.y), (GardenWorld.minX, GardenWorld.maxY));
      final sky = w.move(0, 2, 0).items.single;
      expect((sky.x, sky.y), (GardenWorld.maxX, GardenWorld.minY));
      expect(identical(w.move(3, 0.5, 0.5), w), isTrue);
    });

    test('returning an item to the shop gives all its stars back', () {
      var w = const GardenWorld().buy(_item('fountain'), 20);
      w = w.buy(_item('lantern'), 20);
      expect(w.wallet(20), 0);
      w = w.remove(0);
      expect(w.items.single.id, 'lantern');
      expect(w.wallet(20), 15);
      expect(identical(w.remove(5), w), isTrue);
    });

    test('a saved garden comes back as it was', () {
      final w = const GardenWorld()
          .buy(_item('palm'), 30)
          .buy(_item('pond'), 30)
          .move(0, 0.2, 0.9);
      final back = GardenWorld.decode(w.encode());
      expect([for (final p in back.items) (p.id, p.x, p.y)],
          [for (final p in w.items) (p.id, p.x, p.y)]);
      expect(back.spent, 20);
    });

    test('broken saves and items no longer sold are skipped safely', () {
      for (final raw in [null, '', 'not json', '[1,2]', '{"items": 3}']) {
        expect(GardenWorld.decode(raw).items, isEmpty, reason: '$raw');
      }
      final w = GardenWorld.decode(jsonEncode({
        'items': [
          {'i': 'palm', 'x': 3, 'y': -1},
          {'i': 'castle', 'x': 0.5, 'y': 0.5},
          {'x': 0.5},
          7,
          {'i': 'bush', 'x': 'left'},
        ]
      }));
      expect([for (final p in w.items) p.id], ['palm', 'bush']);
      expect(
          (w.items[0].x, w.items[0].y), (GardenWorld.maxX, GardenWorld.minY));
      expect((w.items[1].x, w.items[1].y), (0.5, 0.62));
      expect(w.spent, 10);
      final many = GardenWorld.decode(jsonEncode({
        'items': [
          for (var k = 0; k < 60; k++) {'i': 'bush', 'x': 0.5, 'y': 0.5},
        ]
      }));
      expect(many.items, hasLength(GardenWorld.maxItems));
    });
  });

  group('garden screen', () {
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<_MemSettings> open(WidgetTester t, Child kid,
        {GardenWorld? saved}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final s = _MemSettings();
      if (saved != null) s.data[GardenWorld.key(kid.id)] = saved.encode();
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid),
          selectedChildIdProvider.overrideWith((_) => kid.id),
          settingsRepositoryProvider.overrideWithValue(s),
        ],
        child: const MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl, child: GardenScreen()),
        ),
      ));
      await settle(t);
      return s;
    }

    String wallet(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('garden_stars'))).data!;

    GardenWorld stored(_MemSettings s) =>
        GardenWorld.decode(s.data[GardenWorld.key(4)]);

    String note(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('garden_note'))).data!;

    testWidgets('one touch picks, a second buys; the flower pops in and saves',
        (t) async {
      final s = await open(t, _kid());
      expect(find.byKey(const Key('garden_empty')), findsOneWidget);
      expect(wallet(t), '7');

      await t.tap(find.byKey(const Key('shop_tulips')));
      await settle(t);
      expect(note(t), 'المس «زهور التوليب» مرة أخرى للشراء');
      expect(find.byKey(const Key('garden_item_0')), findsNothing);

      await t.tap(find.byKey(const Key('shop_tulips')));
      await settle(t);
      expect(find.byKey(const Key('garden_item_0')), findsOneWidget);
      expect(find.byKey(const Key('garden_empty')), findsNothing);
      expect(wallet(t), '4');
      expect(stored(s).items.single.id, 'tulips');
    });

    testWidgets('too few stars says how many more are needed', (t) async {
      final s = await open(t, _kid(stars: 2));
      await t.tap(find.byKey(const Key('shop_tulips')));
      await settle(t);
      expect(note(t), 'ما زلت تحتاج نجمة واحدة. أكمل درسًا لتجمع النجوم');
      await t.tap(find.byKey(const Key('shop_tulips')));
      await settle(t);
      expect(find.byKey(const Key('garden_item_0')), findsNothing);
      expect(wallet(t), '2');
      expect(s.data.containsKey(GardenWorld.key(4)), isFalse);
    });

    testWidgets('the saved garden comes back and an item follows the finger',
        (t) async {
      const saved = GardenWorld(items: [
        PlacedItem('palm', 0.5, 0.62),
        PlacedItem('bush', 0.3, 0.85),
      ]);
      final s = await open(t, _kid(stars: 30), saved: saved);
      expect(find.byKey(const Key('garden_item_0')), findsOneWidget);
      expect(find.byKey(const Key('garden_item_1')), findsOneWidget);
      expect(wallet(t), '20');

      await t.drag(
          find.byKey(const Key('garden_item_0')), const Offset(60, 40));
      await settle(t);
      final palm = stored(s).items.first;
      expect(palm.id, 'palm');
      expect(palm.x, closeTo(0.5 + 60 / 360, 0.01));
      expect(palm.y, greaterThan(0.65));
      expect(wallet(t), '20');
    });

    testWidgets('dragging an item down into the shop returns it with its stars',
        (t) async {
      final s = await open(t, _kid(stars: 30),
          saved: const GardenWorld(items: [PlacedItem('palm', 0.5, 0.62)]));
      expect(wallet(t), '22');

      final g = await t
          .startGesture(t.getCenter(find.byKey(const Key('garden_item_0'))));
      await g.moveBy(const Offset(0, 40));
      await t.pump();
      await g.moveBy(const Offset(0, 340));
      await t.pump();
      expect(findEmoji('↩️'), findsOneWidget);
      await g.up();
      await settle(t);

      expect(find.byKey(const Key('garden_item_0')), findsNothing);
      expect(wallet(t), '30');
      expect(note(t), 'أعدت «نخلة» إلى المتجر، وعادت نجومك إليك');
      expect(stored(s).items, isEmpty);
    });

    testWidgets('little ones see pictures and numbers, no words', (t) async {
      await open(t, _kid(birthYear: 2023));
      expect(find.text('حديقتي'), findsNothing);
      expect(find.byKey(const Key('garden_empty')), findsNothing);
      expect(findEmoji('👇'), findsOneWidget);
      await t.tap(find.byKey(const Key('shop_tulips')));
      await settle(t);
      expect(find.byKey(const Key('garden_note')), findsNothing);
      await t.tap(find.byKey(const Key('shop_tulips')));
      await settle(t);
      expect(find.byKey(const Key('garden_item_0')), findsOneWidget);
    });
  });
}
