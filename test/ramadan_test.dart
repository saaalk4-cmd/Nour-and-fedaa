import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/ramadan.dart';
import 'package:buraq/features/ramadan/ramadan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
      {List<Lesson> lessons = const []}) async {
    Ramadan.now = () => now;
    final settings = _MemSettings();
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        selectedChildProvider.overrideWith((_) async => _kid(age)),
        sectionLessonsProvider.overrideWith((ref, k) async =>
            k.section == 'ramadan' ? lessons : const <Lesson>[]),
      ],
      child: const MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl, child: RamadanScreen())),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    return settings;
  }

  testWidgets('before Ramadan the child sees a countdown', (t) async {
    await show(t, DateTime(2027, 1, 29), 6);
    expect(find.text('باقي 10 أيام على رمضان'), findsOneWidget);
    expect(find.byKey(const Key('deed_pray')), findsNothing);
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
