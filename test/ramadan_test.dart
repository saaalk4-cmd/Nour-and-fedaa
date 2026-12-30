import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/ramadan.dart';
import 'package:buraq/features/hifz/lantern.dart';
import 'package:buraq/features/listening/moon.dart';
import 'package:buraq/features/ramadan/ramadan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';

class _MemSettings extends SettingsRepository {
  final m = <String, String>{};
  @override
  Future<String?> read(String key) async => m[key];
  @override
  Future<void> write(String key, String value) async => m[key] = value;
}

Child _kid(int age) => Child(
    id: 3,
    nickname: 'قمر',
    avatar: 'star',
    birthYear: 2027 - age,
    birthMonth: 1);

void main() {
  setUpAll(loadAppFont);
  final start = DateTime(2027, 2, 8);
  tearDown(() => Ramadan.now = DateTime.now);

  test('days of Ramadan and the countdown', () {
    expect(Ramadan.dayOf(start, DateTime(2027, 2, 7)), isNull);
    expect(Ramadan.dayOf(start, DateTime(2027, 2, 8, 23)), 1);
    expect(Ramadan.dayOf(start, DateTime(2027, 3, 9)), 30);
    expect(Ramadan.dayOf(start, DateTime(2027, 3, 10)), isNull);
    expect(Ramadan.daysUntil(start, DateTime(2027, 1, 29)), 10);
    expect(Ramadan.showCard(start, DateTime(2026, 12, 6)), isFalse);
    expect(Ramadan.showCard(start, DateTime(2027, 1, 20)), isTrue);
    expect(Ramadan.showCard(start, DateTime(2027, 2, 20)), isTrue);
    expect(Ramadan.showCard(start, DateTime(2027, 3, 12)), isFalse);
  });

  test('Ramadan moves every year by the Umm al-Qura calendar', () {
    expect(
        Ramadan.expectedStartFor(DateTime(2026, 12, 14)), DateTime(2027, 2, 8));
    // في رمضان نفسه، وحتى ٣ شوّال، يبقى موعد هذه السنة.
    expect(
        Ramadan.expectedStartFor(DateTime(2027, 3, 1)), DateTime(2027, 2, 8));
    expect(
        Ramadan.expectedStartFor(DateTime(2027, 3, 10)), DateTime(2027, 2, 8));
    // بعد العيد بأيام: رمضان القادم ١٤٤٩.
    expect(
        Ramadan.expectedStartFor(DateTime(2027, 3, 20)), DateTime(2028, 1, 28));
    expect(
        Ramadan.expectedStartFor(DateTime(2028, 12, 1)), DateTime(2029, 1, 16));
  });

  test('Eid day is not day 30 when the month has 29 days', () {
    // رمضان ١٤٤٨ بتقويم أم القرى ٢٩ يومًا: العيد ٩ مارس ٢٠٢٧.
    expect(Ramadan.lengthFor(start), 29);
    expect(Ramadan.dayOf(start, DateTime(2027, 3, 8), 29), 29);
    expect(Ramadan.dayOf(start, DateTime(2027, 3, 9), 29), isNull);
    expect(Ramadan.showCard(start, DateTime(2027, 3, 9), 29), isFalse);
    // بلد يتأخر يومًا (تعديل الأهل -1): ٩ مارس هو اليوم ٣٠.
    expect(Ramadan.lengthFor(start, offset: -1), 30);
    // أول رمضان بعد يوم من أم القرى: الشهر لا يقل عن ٢٩ يومًا.
    expect(Ramadan.lengthFor(DateTime(2027, 2, 9)), 29);
    for (final s in [DateTime(2028, 1, 28), DateTime(2029, 1, 16)]) {
      expect(Ramadan.lengthFor(s), inInclusiveRange(29, 30));
    }
  });

  test('a parent shift counts for this year only', () {
    final now = DateTime(2027, 1, 20);
    expect(Ramadan.effectiveStart(null, now), DateTime(2027, 2, 8));
    expect(Ramadan.effectiveStart(DateTime(2027, 2, 9), now),
        DateTime(2027, 2, 9));
    expect(Ramadan.effectiveStart(DateTime(2027, 2, 7), now),
        DateTime(2027, 2, 7));
    // اختيار سنة ماضية لا يعلق: في ٢٠٢٨ يرجع الموعد المحسوب.
    expect(Ramadan.effectiveStart(DateTime(2027, 2, 9), DateTime(2028, 1, 1)),
        DateTime(2028, 1, 28));
  });

  test('the log survives saving and counts deeds and fasts', () {
    final log = RamadanLog()
        .toggle(1, RamadanDeed.pray)
        .toggle(1, RamadanDeed.help)
        .toggle(2, RamadanDeed.pray)
        .toggle(2, RamadanDeed.pray)
        .setFast(1, RamadanFast.half)
        .setFast(2, RamadanFast.none);
    final back = RamadanLog.fromJson(log.toJson());
    expect(back.on(1), {RamadanDeed.pray, RamadanDeed.help});
    expect(back.on(2), isEmpty);
    expect(back.totalDeeds, 2);
    expect(back.fastDays, 1);
    expect(RamadanLog.fromJson('not json').totalDeeds, 0);
  });

  test('a lantern lights after 7 days of good deeds in its ten', () {
    var log = RamadanLog();
    for (var d = 1; d <= 6; d++) {
      log = log.toggle(d, RamadanDeed.dua);
    }
    log = log.toggle(11, RamadanDeed.dua);
    expect(log.activeDaysIn(0), 6);
    expect(log.lanternLit(0), isFalse);
    log = log.toggle(10, RamadanDeed.help);
    expect(log.lanternLit(0), isTrue);
    expect(log.activeDaysIn(1), 1);
    expect(log.lanternLit(2), isFalse);
  });

  Future<_MemSettings> show(WidgetTester t, DateTime now, int age,
      {List<Lesson> lessons = const [],
      Map<int, int> deeds = const {},
      Widget page = const RamadanScreen(),
      Size screen = const Size(432, 960)}) async {
    Ramadan.now = () => now;
    // [deeds]: كم عملًا في كل يوم.
    final settings = _MemSettings()
      ..m['ramadan_log_3_1448'] = RamadanLog(deeds: {
        for (final MapEntry(key: day, value: n) in deeds.entries)
          day: RamadanDeed.values.take(n).toSet()
      }).toJson();
    t.view.physicalSize = screen * 2.5;
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        selectedChildProvider.overrideWith((_) async => _kid(age)),
        sectionLessonsProvider.overrideWith((ref, k) async =>
            k.section == 'ramadan' ? lessons : const <Lesson>[]),
      ],
      child: MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(textDirection: TextDirection.rtl, child: page)),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    return settings;
  }

  testWidgets('before Ramadan the child sees a countdown', (t) async {
    await show(t, DateTime(2027, 1, 29), 6);
    expect(find.text('بقي 10 أيام على رمضان'), findsOneWidget);
    expect(find.byKey(const Key('deed_pray')), findsNothing);
  });

  testWidgets('«إن شاء الله» is never divided between two lines', (t) async {
    void whole(Finder title) {
      final p = t.renderObject<RenderParagraph>(
          find.descendant(of: title, matching: find.byType(RichText)));
      final text = p.text.toPlainText();
      final from = text.indexOf('إن');
      final lines = p
          .getBoxesForSelection(
              TextSelection(baseOffset: from, extentOffset: text.length))
          .map((box) => box.top.round());
      expect(lines.toSet(), hasLength(1), reason: '$text ${p.size}');
    }

    for (final width in [432.0, 360.0, 320.0]) {
      final screen = Size(width, 800);
      await show(t, DateTime(2027, 2, 7), 6, screen: screen);
      whole(find.textContaining('رمضان غدًا'));
      await show(t, DateTime(2027, 3, 10), 6, screen: screen);
      whole(find.textContaining('انتهى رمضان هذا العام'));
      await show(t, DateTime(2027, 2, 7), 6,
          screen: screen, page: const Scaffold(body: RamadanCard()));
      whole(find.textContaining('رمضان غدًا'));
    }
  });

  testWidgets('in Ramadan the child marks deeds; fasting only for 8+',
      (t) async {
    final settings = await show(t, DateTime(2027, 2, 12), 6);
    expect(find.text('اليوم 5 من رمضان'), findsOneWidget);
    expect(find.byKey(const Key('fast_full')), findsNothing);
    await t.tap(find.byKey(const Key('deed_pray')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(RamadanLog.fromJson(settings.m['ramadan_log_3_1448']).on(5),
        {RamadanDeed.pray});
    expect(find.text('ما شاء الله! 1 من الأعمال الطيبة'), findsOneWidget);
  });

  testWidgets('older children can record a training fast', (t) async {
    final settings = await show(t, DateTime(2027, 2, 12), 10);
    await t.tap(find.byKey(const Key('fast_half')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(RamadanLog.fromJson(settings.m['ramadan_log_3_1448']).fasts[5],
        RamadanFast.half);
  });

  Finder key(String name) => find.byKey(Key(name), skipOffstage: false);

  testWidgets('a day keeps its number, and its moon is as bright as its good',
      (t) async {
    await show(t, DateTime(2027, 2, 12), 6, deeds: {1: 6, 2: 3, 3: 1});
    double light(int day) => t
        .widgetList<CustomPaint>(find.descendant(
            of: key('moon_$day'),
            matching: find.byType(CustomPaint, skipOffstage: false),
            skipOffstage: false))
        .map((w) => w.painter)
        .whereType<MoonPainter>()
        .fold(0, (_, moon) => moon.light);
    expect([for (var d = 1; d <= 4; d++) light(d)], [1, 0.5, 1 / 6, 0]);
    for (var d = 1; d <= 29; d++) {
      expect(
          find.descendant(
              of: key('moon_$d'),
              matching: find.text('$d', skipOffstage: false),
              skipOffstage: false),
          findsOneWidget);
    }
  });

  testWidgets('a lantern grows brighter with every day of good', (t) async {
    await show(t, DateTime(2027, 3, 1), 6, deeds: {
      for (var d = 1; d <= 7; d++) d: 1, // أول عشر: اكتمل
      for (var d = 11; d <= 14; d++) d: 2,
      21: 1,
    });
    final lights = [
      for (var ten = 0; ten < 3; ten++)
        t
            .widget<SurahLantern>(find.descendant(
                of: key('lantern_$ten'),
                matching: find.byType(SurahLantern, skipOffstage: false),
                skipOffstage: false))
            .glow
    ];
    expect(lights[0], 1);
    expect(lights[1], inExclusiveRange(lights[2], 1));
    expect(lights[2], greaterThan(0));
  });

  testWidgets('a day full of good is a party, once', (t) async {
    await show(t, DateTime(2027, 2, 12), 6, deeds: {5: 5});
    final party = find.byKey(const Key('confetti'));
    expect(party, findsNothing);
    await t.tap(key('deed_${RamadanDeed.values.last.name}'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(party, findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(party, findsNothing);
  });

  testWidgets('the seventh day of good lights a lantern, and the child is told',
      (t) async {
    // هاتف صغير: آخر الأعمال تحت حدّ الشاشة، والفرحة فوقه.
    await show(t, DateTime(2027, 2, 14), 6,
        screen: const Size(360, 560),
        deeds: {for (var d = 1; d <= 6; d++) d: 1});
    final news = find.text('أضاء فانوس العشر الأولى!');
    await t.ensureVisible(key('deed_dua'));
    await t.pump();
    expect(key('ramadan_day').hitTestable(), findsNothing);
    expect(news, findsNothing);
    await t.tap(key('deed_dua'));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(news.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('confetti')), findsOneWidget);
    // ولا يبقى الخبر ليوم آخر.
    await t.ensureVisible(key('moon_2'));
    await t.pump();
    await t.tap(key('moon_2'));
    for (var i = 0; i < 25; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(news, findsNothing);
  });

  testWidgets('a past day opens at the top, with a way back to today',
      (t) async {
    await show(t, DateTime(2027, 2, 12), 6, deeds: {3: 2});
    expect(key('ramadan_today'), findsNothing);
    await t.ensureVisible(key('moon_3'));
    await t.pump();
    await t.tap(key('moon_3'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('يوم 3 من رمضان').hitTestable(), findsOneWidget);
    expect(find.text('ما شاء الله! 2 من الأعمال الطيبة'), findsOneWidget);
    await t.tap(find.byKey(const Key('ramadan_today')));
    await t.pump();
    expect(find.text('اليوم 5 من رمضان'), findsOneWidget);
    expect(find.text('ماذا فعلت من خير؟'), findsOneWidget);
    expect(key('ramadan_today'), findsNothing);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('on a tablet a row of moons is the ten days of one lantern',
      (t) async {
    double row(int day) => t.getCenter(key('moon_$day')).dy;
    await show(t, DateTime(2027, 2, 12), 6, screen: const Size(800, 1280));
    expect([row(10), row(11) > row(10), row(20), row(21) > row(20)],
        [row(1), true, row(11), true]);
    // وعلى الهاتف ستة، ليبقى القمر بحجم الإصبع.
    await t.pumpWidget(const SizedBox());
    await show(t, DateTime(2027, 2, 12), 6, screen: const Size(360, 760));
    expect(row(6), row(1));
    expect(t.getSize(key('moon_1')).width, greaterThan(44));
  });

  testWidgets('the fast is named after the day the child picked', (t) async {
    await show(t, DateTime(2027, 2, 12), 10);
    expect(find.textContaining('صيامي اليوم'), findsOneWidget);
    await t.ensureVisible(key('moon_3'));
    await t.pump();
    await t.tap(key('moon_3'));
    await t.pump();
    expect(
        find.textContaining('صيامي اليوم', skipOffstage: false), findsNothing);
    expect(find.textContaining('صيامي في يوم 3', skipOffstage: false),
        findsOneWidget);
  });

  Lesson ramadanLesson(bool verified) => Lesson.fromJson({
        'id': 'r_a_suhoor',
        'title': 'السحور',
        'band': 'atfal',
        'section': 'ramadan',
        'source_type': 'sahih_sunnah',
        'content_verified': verified,
        'steps': [
          {'type': 'reward', 'stars': 3}
        ],
      });

  testWidgets('lanterns show, and Ramadan lessons appear only when approved',
      (t) async {
    await show(t, DateTime(2027, 2, 12), 6, lessons: [ramadanLesson(false)]);
    expect(find.byKey(const Key('lantern_0'), skipOffstage: false),
        findsOneWidget);
    expect(
        find.byKey(const Key('ramadan_lesson_r_a_suhoor'), skipOffstage: false),
        findsNothing);
  });

  testWidgets('an approved Ramadan lesson is listed', (t) async {
    await show(t, DateTime(2027, 1, 29), 6, lessons: [ramadanLesson(true)]);
    expect(
        find.byKey(const Key('ramadan_lesson_r_a_suhoor'), skipOffstage: false),
        findsOneWidget);
  });
}
