import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/coloring.dart';
import 'package:buraq/features/coloring/coloring_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

Child _kid({int birthYear = 2020}) => Child(
    id: 4,
    nickname: 'سلمى',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1);

/// خريطة 4×2: الصف الأول 1 1 2 2، والثاني 1 3 3 2.
Uint8List _tiny() => Uint8List.fromList([
      ...ascii.encode('RGN1'),
      4, 0, 2, 0, 3, 0, //
      1, 2, 2, 2, 1, 1, 3, 2, 2, 1,
    ]);

RegionMap _asset(ColoringPage p) =>
    RegionMap.parse(File(p.regions).readAsBytesSync());

void main() {
  group('region maps', () {
    test('a run-length map reads back pixel by pixel', () {
      final m = RegionMap.parse(_tiny());
      expect((m.width, m.height, m.count), (4, 2, 3));
      expect(m.ids, [1, 1, 2, 2, 1, 3, 3, 2]);
      expect(m.areas.sublist(1), [3, 3, 2]);
      expect(m.background, 1);
      expect(m.at(0, 0), 1);
      expect(m.at(0.99, 0.99), 2);
      expect(m.at(0.5, 0.9), 3);
      expect(m.at(-1, 5), 1, reason: 'clamped to the page');
    });

    test('broken maps are refused instead of misread', () {
      final good = _tiny();
      expect(() => RegionMap.parse(Uint8List.fromList([1, 2, 3])),
          throwsFormatException);
      expect(
          () => RegionMap.parse(
              Uint8List.fromList([...ascii.encode('PNG1'), ...good.skip(4)])),
          throwsFormatException);
      expect(() => RegionMap.parse(good.sublist(0, good.length - 2)),
          throwsFormatException);
      final badId = Uint8List.fromList(good)..[10] = 9;
      expect(() => RegionMap.parse(badId), throwsFormatException);
    });

    test('completion counts the drawing by area, not the paper around it', () {
      final m = RegionMap.parse(_tiny());
      expect(m.completion({}), 0);
      expect(m.completion({2: 0}), closeTo(3 / 5, 1e-9));
      expect(m.completion({1: 4, 2: 0, 3: 7}), 1);
    });

    test('rendering paints each region its color and leaves the rest white',
        () {
      final m = RegionMap.parse(_tiny());
      final px = m.render({2: 0, 3: 99});
      expect(px.length, 4 * 2 * 4);
      expect(px.sublist(0, 4), [255, 255, 255, 255]);
      expect(px.sublist(8, 12), [0xE8, 0x4A, 0x4A, 0xFF]);
      expect(px.sublist(20, 24), [255, 255, 255, 255],
          reason: 'a color outside the box is ignored');
      final small = m.render({2: 7}, stride: 2);
      expect(small.length, 2 * 1 * 4);
      expect(small.sublist(4, 8), [0x3F, 0x7F, 0xDB, 0xFF]);
    });

    test('every page has its outlines and a sound region map', () {
      expect(coloringPages.map((p) => p.id).toSet(),
          hasLength(coloringPages.length));
      for (final p in coloringPages) {
        expect(File(p.lines).existsSync(), isTrue, reason: p.lines);
        final m = _asset(p);
        expect((m.width, m.height), (512, 512), reason: p.id);
        expect(m.count, greaterThanOrEqualTo(10), reason: p.id);
        expect(m.areas[m.background], greaterThan(512 * 512 ~/ 10),
            reason: '${p.id} paper');
      }
      expect(File('assets/brand/coloring/sample.webp').existsSync(), isTrue);
    });
  });

  group('coloring book', () {
    test('painting, erasing and saving a page', () {
      var p = const PageFills().paint(3, 2).paint(5, 7);
      expect(p.fills, {3: 2, 5: 7});
      p = p.paint(3, coloringEraser);
      expect(p.fills, {5: 7});
      final book = const ColoringBook()
          .withPage('sea', p)
          .withPage('mosque', const PageFills(fills: {1: 4}, done: true));
      final back = ColoringBook.decode(book.encode());
      expect(back.page('sea').fills, {5: 7});
      expect(back.page('sea').done, isFalse);
      expect(back.page('mosque').done, isTrue);
      expect(back.page('tree').fills, isEmpty);
    });

    test('broken saves and pages no longer in the book are skipped', () {
      for (final raw in [null, '', '{', '[]', '{"pages": 1}']) {
        expect(ColoringBook.decode(raw).pages, isEmpty, reason: '$raw');
      }
      final b = ColoringBook.decode(jsonEncode({
        'pages': {
          'castle': {
            'f': {'1': 2}
          },
          'sea': {
            'f': {'1': 2, 'x': 3, '4': 99, '5': 'red', '6': coloringEraser},
            'done': 'yes',
          },
        }
      }));
      expect(b.pages.keys, ['sea']);
      expect(b.page('sea').fills, {1: 2});
      expect(b.page('sea').done, isFalse);
    });
  });

  group('coloring screens', () {
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<_MemSettings> open(WidgetTester t, Widget screen,
        {Child? kid, ColoringBook? saved}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = kid ?? _kid();
      final s = _MemSettings();
      if (saved != null) s.data[ColoringBook.key(k.id)] = saved.encode();
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => screen),
        GoRoute(
            path: '/coloring/:page',
            builder: (_, at) =>
                ColoringPageScreen(pageId: at.pathParameters['page']!)),
      ]);
      addTearDown(router.dispose);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, page) =>
              Directionality(textDirection: TextDirection.rtl, child: page!),
        ),
      ));
      await settle(t);
      return s;
    }

    PageFills stored(_MemSettings s, String page) =>
        ColoringBook.decode(s.data[ColoringBook.key(4)]).page(page);

    testWidgets('the book shows every page with its name', (t) async {
      await open(t, const ColoringBookScreen());
      for (final p in coloringPages.take(4)) {
        expect(find.byKey(Key('coloring_page_${p.id}')), findsOneWidget);
        expect(find.text(p.name), findsOneWidget);
      }
      // صور الشبكة تتفك صغيرة (512) مش 1024 كاملة.
      final img = t.widget<Image>(find.descendant(
          of: find.byKey(const Key('coloring_page_mosque')),
          matching: find.byType(Image)));
      expect(img.image, isA<ResizeImage>());
      expect((img.image as ResizeImage).width, 512);
    });

    testWidgets('the book shows what was just colored', (t) async {
      final s = await open(t, const ColoringBookScreen());
      final page = find.byKey(const Key('coloring_page_mosque'));
      Map<int, int> colors() => t
          .widget<FillLayer>(
              find.descendant(of: page, matching: find.byType(FillLayer)))
          .fills;
      expect(colors(), isEmpty);
      await t.tap(page);
      await settle(t);
      await t.tap(find.byKey(const Key('coloring_canvas')));
      await settle(t);
      await t.pageBack();
      await settle(t);
      expect(colors(), isNotEmpty);
      expect(colors(), stored(s, 'mosque').fills);
    });

    testWidgets('little ones see the pictures without words', (t) async {
      await open(t, const ColoringBookScreen(), kid: _kid(birthYear: 2023));
      expect(find.byKey(const Key('coloring_page_mosque')), findsOneWidget);
      expect(find.text('المسجد'), findsNothing);
      expect(find.text('لوّن'), findsNothing);
    });

    testWidgets('a touch colors the region; pick, undo, erase and start over',
        (t) async {
      final page = coloringPageById('mosque')!;
      final center = _asset(page).at(0.5, 0.5);
      final s = await open(t, const ColoringPageScreen(pageId: 'mosque'));
      final canvas = find.byKey(const Key('coloring_canvas'));

      await t.tap(canvas);
      await settle(t);
      expect(stored(s, 'mosque').fills, {center: 0});

      await t.tap(find.byKey(const Key('coloring_color_7')));
      await t.tap(canvas);
      await settle(t);
      expect(stored(s, 'mosque').fills, {center: 7});

      await t.tap(find.byKey(const Key('coloring_undo')));
      await settle(t);
      expect(stored(s, 'mosque').fills, {center: 0});

      await t.tap(find.byKey(const Key('coloring_color_$coloringEraser')));
      await t.tap(canvas);
      await settle(t);
      expect(stored(s, 'mosque').fills, isEmpty);

      await t.tap(find.byKey(const Key('coloring_color_3')));
      await t.tap(canvas);
      await settle(t);
      await t.tap(find.byKey(const Key('coloring_clear')));
      await settle(t);
      await t.tap(find.byKey(const Key('coloring_clear_yes')));
      await settle(t);
      expect(stored(s, 'mosque').fills, isEmpty);
    });

    testWidgets('finishing the drawing celebrates once and marks the page',
        (t) async {
      final page = coloringPageById('crescent')!;
      final m = _asset(page);
      final center = m.at(0.5, 0.5);
      final saved = const ColoringBook().withPage(
          'crescent',
          PageFills(fills: {
            for (var id = 1; id <= m.count; id++)
              if (id != center && id != m.background) id: 2,
          }));
      final s = await open(t, const ColoringPageScreen(pageId: 'crescent'),
          saved: saved);
      expect(find.byKey(const Key('coloring_done')), findsNothing);

      await t.tap(find.byKey(const Key('coloring_canvas')));
      await settle(t);
      expect(find.byKey(const Key('coloring_done')), findsOneWidget);
      expect(stored(s, 'crescent').done, isTrue);
    });
  });
}
