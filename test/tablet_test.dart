import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/family_challenge.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/sections.dart';
import 'package:buraq/features/play/memory_screen.dart';
import 'package:buraq/features/play/word_screen.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';

const _content = Key('content');

void _size(WidgetTester t, double w, double h, {double dpr = 2}) {
  t.view.devicePixelRatio = dpr;
  t.view.physicalSize = Size(w * dpr, h * dpr);
  addTearDown(t.view.reset);
}

/// الشاشة كما في التطبيق: [PhoneWidth] تلفّ كل الصفحات والنوافذ.
Widget _app(Widget home, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        builder: (_, child) => Directionality(
            textDirection: TextDirection.rtl, child: PhoneWidth(child: child!)),
        home: home,
      ),
    );

Child _kid(int age) => Child(
      id: 1,
      nickname: 'عبد الرحمن',
      avatar: 'star',
      birthYear: DateTime.now().year - age,
      birthMonth: 1,
    );

/// القصة من ملفها مباشرة (ذاكرة rootBundle لا تعبر من اختبار لآخر).
final _story = storyProvider.overrideWith((_, id) async => Story.fromJson(
    jsonDecode(File('assets/content/stories/$id.json').readAsStringSync())
        as Map<String, dynamic>));

/// هاتف لم يُحفظ عليه شيء بعد.
class _NothingYet extends SettingsRepository {
  @override
  Future<String?> read(String key) async => null;
}

void main() {
  setUpAll(loadAppFont);

  group('fit', () {
    ({double scale, double width}) fit(double w, double h) =>
        PhoneWidth.fit(Size(w, h));

    test('phones keep their own size', () {
      for (final (w, h) in [(360.0, 640.0), (412.0, 915.0), (600.0, 960.0)]) {
        expect(fit(w, h), (scale: 1.0, width: w));
      }
    });

    test('an upright tablet is filled edge to edge', () {
      for (final (w, h) in [
        (768.0, 1024.0),
        (800.0, 1280.0),
        (834.0, 1194.0),
        (1024.0, 1366.0),
      ]) {
        final f = fit(w, h);
        expect(f.scale, greaterThan(1.2), reason: '$w×$h');
        expect(f.width * f.scale, closeTo(w, 0.01), reason: '$w×$h');
        expect(f.width, inInclusiveRange(600, 640), reason: '$w×$h');
      }
    });

    test('a sideways tablet keeps a phone-wide column and never shrinks', () {
      for (final (w, h) in [
        (1280.0, 800.0),
        (1024.0, 768.0),
        (1024.0, 552.0),
        (1366.0, 1024.0),
      ]) {
        final f = fit(w, h);
        expect(f.scale, greaterThanOrEqualTo(1), reason: '$w×$h');
        expect(f.width, 600, reason: '$w×$h');
        expect(f.width * f.scale, lessThan(w * 0.8), reason: '$w×$h');
      }
    });
  });

  testWidgets('phone: content uses the full width', (t) async {
    _size(t, 392, 850, dpr: 2.75);
    await t.pumpWidget(_app(const SizedBox.expand(key: _content)));
    expect(
        t.getRect(find.byKey(_content)), const Rect.fromLTWH(0, 0, 392, 850));
  });

  testWidgets('upright tablet: drawn like a phone, then enlarged to fill',
      (t) async {
    _size(t, 800, 1200);
    Size? screen;
    await t.pumpWidget(_app(Builder(builder: (c) {
      screen = MediaQuery.sizeOf(c);
      return const SizedBox.expand(key: _content);
    })));
    expect(screen, const Size(600, 900));
    expect(t.getSize(find.byKey(_content)), const Size(600, 900));
    final box = t.getRect(find.byKey(_content));
    expect(box.left, closeTo(0, 0.01));
    expect(box.right, closeTo(800, 0.01));
    expect(box.bottom, closeTo(1200, 0.01));
  });

  testWidgets('touches land where the finger is, in the page\'s own units',
      (t) async {
    _size(t, 800, 1200);
    Offset? at;
    await t.pumpWidget(_app(GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => at = d.localPosition,
      child: const SizedBox.expand(),
    )));
    await t.tapAt(const Offset(400, 1000));
    expect(at!.dx, closeTo(300, 0.01));
    expect(at!.dy, closeTo(750, 0.01));
  });

  testWidgets('bars and keyboard are measured in the page\'s own units',
      (t) async {
    _size(t, 800, 1200);
    t.view.padding = const FakeViewPadding(top: 48, bottom: 96); // 24 و48 منطقي
    t.view.viewInsets = const FakeViewPadding(bottom: 800); // كيبورد 400 منطقي
    late MediaQueryData mq;
    await t.pumpWidget(_app(Builder(builder: (c) {
      mq = MediaQuery.of(c);
      return const SizedBox();
    })));
    expect(mq.padding.top, closeTo(18, 0.01));
    expect(mq.viewInsets.bottom, closeTo(300, 0.01));
    // الحرف على الشاشة بحجمه المكبَّر، فتُختار له صور بدقته.
    expect(mq.devicePixelRatio, closeTo(2 * 800 / 600, 0.01));
  });

  testWidgets('sideways tablet: centered column, side bars do not touch it',
      (t) async {
    _size(t, 1024, 552);
    t.view.padding = const FakeViewPadding(left: 96, top: 48);
    late MediaQueryData mq;
    await t.pumpWidget(_app(Builder(builder: (c) {
      mq = MediaQuery.of(c);
      return const SizedBox.expand(key: _content);
    })));
    expect(
        t.getRect(find.byKey(_content)), const Rect.fromLTWH(212, 0, 600, 552));
    expect(mq.padding.left, 0); // الشريط الجانبي على السماء لا على العمود
    expect(mq.padding.top, 24);
  });

  testWidgets('turning the tablet keeps the open screen as it was', (t) async {
    _size(t, 800, 1280);
    var count = 0;
    await t.pumpWidget(_app(StatefulBuilder(
      builder: (_, set) => Center(
        child: TextButton(
            onPressed: () => set(() => count++), child: Text('عدّ $count')),
      ),
    )));
    final state = t.state(find.byType(StatefulBuilder));
    await t.tap(find.byType(TextButton));
    await t.pump();
    t.view.physicalSize = const Size(2560, 1600);
    await t.pumpAndSettle();
    expect(find.text('عدّ 1'), findsOneWidget);
    expect(t.state(find.byType(StatefulBuilder)), same(state));
    // ونافذة على العمود تُلمس في مكانها.
    await t.tap(find.byType(TextButton));
    await t.pump();
    expect(find.text('عدّ 2'), findsOneWidget);
  });

  group('phones stay upright', () {
    late List<List<String>> asked;
    setUp(() {
      asked = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          asked.add((call.arguments as List).cast<String>());
        }
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    Future<void> show(WidgetTester t, double w, double h) async {
      _size(t, w, h);
      await t.pumpWidget(MaterialApp(
        builder: (_, child) => PortraitPhones(child: child!),
        home: const SizedBox(),
      ));
      await t.pump();
    }

    testWidgets('a phone is locked once, whatever changes later', (t) async {
      await show(t, 412, 915);
      await show(t, 412, 880); // فتح شريط أو كيبورد
      expect(asked, [
        ['DeviceOrientation.portraitUp']
      ]);
    });

    testWidgets('a phone opened in a sideways hand is locked too', (t) async {
      await show(t, 915, 412);
      expect(asked.single, ['DeviceOrientation.portraitUp']);
    });

    testWidgets('a 7-inch tablet turns freely and never flips back and forth',
        (t) async {
      // شريط النظام ينقص ارتفاعه بالعرض إلى 552، دون حدّ التابلت.
      await show(t, 1024, 552);
      await show(t, 600, 976);
      await show(t, 1024, 552);
      expect(asked, [hasLength(DeviceOrientation.values.length)]);
    });

    testWidgets('a folding phone is freed when it opens', (t) async {
      await show(t, 373, 841);
      await show(t, 673, 841);
      expect(asked, [
        ['DeviceOrientation.portraitUp'],
        hasLength(DeviceOrientation.values.length),
      ]);
    });
  });

  group('toddler home', () {
    for (final (name, w, h) in [
      ('smallest phone', 320.0, 568.0),
      ('small phone', 360.0, 640.0),
      ('common phone', 393.0, 780.0),
      ('upright tablet', 800.0, 1280.0),
      ('sideways small tablet', 1024.0, 552.0),
    ]) {
      testWidgets('$name: all six sections stay big, and the rest scrolls',
          (t) async {
        _size(t, w, h);
        await t.pumpWidget(_app(
          homeForBand(_kid(3), const {}),
          overrides: [
            // أطول حال: حصة اليوم وزر المراجعة معًا.
            dueReviewProvider.overrideWith((_) async => const ['t_adab_food']),
            familyChallengeProvider.overrideWith(
                (_) async => const FamilyChallenge(done: 3, goal: 4, kids: 2)),
            todaySessionProvider.overrideWith((_) async => (
                  session: const CourseSession(
                      n: 5,
                      unit: 1,
                      unitTitle: 'أنا وربي',
                      lessons: ['a', 'b']),
                  done: {'a'},
                  total: 70
                )),
          ],
        ));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        for (final s in toddlerTiles) {
          final tile = find.byKey(Key('toddler_tile_${s.id}'));
          final r = t.getRect(tile);
          expect(r.width, greaterThan(84), reason: s.id);
          expect(r.height, greaterThan(92), reason: s.id);
          // والاسم مقروء: لم يصغر عن 11.
          final label = find.descendant(
              of: tile, matching: find.text(s.title, skipOffstage: false));
          expect(t.getRect(label).height, greaterThan(14), reason: s.id);
        }
        await t.scrollUntilVisible(find.byKey(const Key('open_balloons')), 200,
            scrollable: find
                .descendant(
                    of: find.byKey(const Key('toddler_scroll')),
                    matching: find.byType(Scrollable))
                .first);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('sideways small tablet', () {
    testWidgets('story: the words stand beside the picture', (t) async {
      _size(t, 1024, 552);
      await t.pumpWidget(
          _app(const StoryScreen(storyId: 's_dove_ant'), overrides: [
        selectedChildProvider.overrideWith((_) async => _kid(6)),
        _story,
      ]));
      await t.pumpAndSettle();
      final picture = t.getRect(find.byKey(const Key('story_image_0')));
      final text = t.getRect(find.byKey(const Key('story_text_0')));
      expect(text.right, lessThan(picture.left)); // يمين ثم يسار
      expect(text.bottom,
          lessThan(t.getRect(find.byKey(const Key('story_next'))).top));
    });

    testWidgets('upright, the words stay under the picture', (t) async {
      _size(t, 393, 780);
      await t.pumpWidget(
          _app(const StoryScreen(storyId: 's_dove_ant'), overrides: [
        selectedChildProvider.overrideWith((_) async => _kid(6)),
        _story,
      ]));
      await t.pumpAndSettle();
      expect(
          t.getRect(find.byKey(const Key('story_text_0'))).top,
          greaterThan(
              t.getRect(find.byKey(const Key('story_image_0'))).bottom));
    });

    testWidgets('memory: full rows of cards as big as the space allows',
        (t) async {
      for (final (w, h) in [(1024.0, 552.0), (360.0, 640.0), (800.0, 1280.0)]) {
        _size(t, w, h);
        await t.pumpWidget(_app(const MemoryGameScreen(), overrides: [
          selectedChildProvider.overrideWith((_) async => _kid(6)),
          settingsRepositoryProvider.overrideWithValue(_NothingYet()),
        ]));
        await t.pumpAndSettle();
        final rows = <double, int>{};
        var i = 0;
        for (; find.byKey(Key('memory_card_$i')).evaluate().isNotEmpty; i++) {
          final r = t.getRect(find.byKey(Key('memory_card_$i')));
          rows.update(r.top.roundToDouble(), (n) => n + 1, ifAbsent: () => 1);
          expect(min(r.width, r.height), greaterThan(60), reason: '$w×$h');
        }
        expect(i, greaterThan(5));
        expect(rows.values.toSet(), hasLength(1), reason: '$w×$h: $rows');
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('word game: the letters are on the screen', (t) async {
      _size(t, 1024, 552);
      await t.pumpWidget(_app(const WordGameScreen(seed: 1), overrides: [
        selectedChildProvider.overrideWith((_) async => _kid(6)),
        settingsRepositoryProvider.overrideWithValue(_NothingYet()),
      ]));
      await t.pumpAndSettle();
      final slots = t.getRect(find.byKey(const Key('word_slots')));
      final tile = t.getRect(find.byKey(const Key('word_tile_0')));
      expect(tile.top, greaterThan(slots.bottom));
      expect(tile.bottom, lessThan(552));
    });
  });
}
