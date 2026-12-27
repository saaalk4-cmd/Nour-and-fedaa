import 'dart:convert';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/app_font.dart';
import 'helpers/large_text.dart';

class _Settings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// الإثنين ١٤ ديسمبر ٢٠٢٦، السادسة مساءً.
final _today = DateTime(2026, 12, 14, 18);

Child _kid(int age) => Child(
    id: 5,
    nickname: 'يوسف',
    avatar: 'star',
    birthYear: DateTime.now().year - age,
    birthMonth: 1);

void main() {
  group('prayer log', () {
    test('marks, unmarks and counts the five prayers of a day', () {
      var log = const PrayerLog();
      final morning = DateTime(2026, 12, 14, 6);
      log = log.toggle(morning, Prayer.fajr).toggle(morning, Prayer.asr);
      expect(log.countOn(_today), 2);
      expect(log.done(_today, Prayer.fajr), isTrue);
      expect(log.done(_today, Prayer.dhuhr), isFalse);
      log = log.toggle(_today, Prayer.fajr).toggle(_today, Prayer.asr);
      expect(log.isEmpty, isTrue, reason: 'an empty day is not kept');
      for (final p in Prayer.values) {
        log = log.toggle(_today, p);
      }
      expect(log.fullOn(DateTime(2026, 12, 14, 23, 59)), isTrue);
      expect(log.countOn(DateTime(2026, 12, 13)), 0);
    });

    test('the week is the last seven days, across months too', () {
      final w = PrayerLog.week(_today);
      expect(w.first, DateTime(2026, 12, 8));
      expect(w.last, DateTime(2026, 12, 14));
      expect(PrayerLog.week(DateTime(2026, 3, 2)).first, DateTime(2026, 2, 24));

      final log = const PrayerLog()
          .toggle(_today, Prayer.fajr)
          .toggle(_today, Prayer.isha)
          .toggle(DateTime(2026, 12, 8), Prayer.dhuhr)
          .toggle(DateTime(2026, 12, 7), Prayer.dhuhr);
      expect(log.weekTotal(_today), 3);
    });

    test('decode keeps good days and drops old, future and broken ones', () {
      final raw = jsonEncode({
        'v': 1,
        'd': {
          '2026-12-14': 31,
          '2026-12-13': 5,
          '2026-08-16': 2, // آخر يوم يُحتفظ به (١٢٠ يومًا)
          '2026-08-15': 3,
          '2026-12-15': 1, // في المستقبل
          '2026-02-30': 1, // تاريخ غير موجود
          '2026-12-1': 1,
          '2026-12-12': 0,
          '2026-12-11': 32,
          '2026-12-10': 'x',
        },
      });
      final log = PrayerLog.decode(raw, now: _today);
      expect(log.days, {'2026-12-14': 31, '2026-12-13': 5, '2026-08-16': 2});
      expect(PrayerLog.decode(log.encode(), now: _today).days, log.days);
      for (final bad in [null, '', '[', '{"d":[]}', '"x"']) {
        expect(PrayerLog.decode(bad, now: _today).isEmpty, isTrue);
      }
    });

    test('counts are said in proper Arabic', () {
      expect(prayersCountText(0), 'لا صلوات');
      expect(prayersCountText(1), 'صلاة واحدة');
      expect(prayersCountText(2), 'صلاتان');
      expect(prayersCountText(3), '3 صلوات');
      expect(prayersCountText(10), '10 صلوات');
      expect(prayersCountText(11), '11 صلاة');
      expect(prayersCountText(35), '35 صلاة');
    });
  });

  group('prayer screens', () {
    setUp(() => PrayerClock.now = () => _today);
    tearDown(() => PrayerClock.now = DateTime.now);

    Future<_Settings> pumpHome(WidgetTester t,
        {required int age, _Settings? settings}) async {
      // شاشة طويلة: خط الاختبار عريض فتلتف الكلمات وتطول الصفوف.
      t.view.physicalSize = const Size(1080, 3900);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final s = settings ?? _Settings();
      final kid = _kid(age);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(
                body: ListView(
                    padding: const EdgeInsets.all(16),
                    children: const [PrayerTodayCard()]))),
        GoRoute(path: '/prayers', builder: (_, __) => const PrayerWeekScreen()),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid),
          selectedChildIdProvider.overrideWith((_) => kid.id),
          settingsRepositoryProvider.overrideWithValue(s),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, c) =>
              Directionality(textDirection: TextDirection.rtl, child: c!),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      return s;
    }

    Future<void> tap(WidgetTester t, String key) async {
      await t.tap(find.byKey(Key(key)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }

    PrayerLog saved(_Settings s) =>
        PrayerLog.decode(s.data[PrayerLog.key(5)], now: _today);

    testWidgets('the card waits until the child is seven', (t) async {
      await pumpHome(t, age: 6);
      expect(find.byKey(const Key('prayer_today_card')), findsNothing);
    });

    testWidgets('a 9-year-old marks the five prayers and is cheered once',
        (t) async {
      final s = await pumpHome(t, age: 9);
      expect(find.text('صلواتي اليوم'), findsOneWidget);
      expect(find.text('0/5'), findsOneWidget);

      await tap(t, 'prayer_fajr');
      expect(find.text('1/5'), findsOneWidget);
      expect(saved(s).done(_today, Prayer.fajr), isTrue);
      await tap(t, 'prayer_fajr');
      expect(find.text('0/5'), findsOneWidget);
      expect(saved(s).isEmpty, isTrue);

      for (final p in Prayer.values) {
        await tap(t, 'prayer_${p.name}');
      }
      expect(find.text('5/5'), findsOneWidget);
      expect(find.byKey(const Key('prayer_all_done')), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsOneWidget);
      expect(saved(s).fullOn(_today), isTrue);
      await t.pump(const Duration(seconds: 2));

      // فتح الرئيسية من جديد: الحالة محفوظة، والاحتفال لا يتكرر.
      await t.pumpWidget(const SizedBox());
      await pumpHome(t, age: 9, settings: s);
      expect(find.text('5/5'), findsOneWidget);
      expect(find.byKey(const Key('prayer_all_done')), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsNothing);
    });

    testWidgets('fast taps on different prayers are all kept', (t) async {
      final s = await pumpHome(t, age: 8);
      await t.tap(find.byKey(const Key('prayer_dhuhr')));
      await t.tap(find.byKey(const Key('prayer_asr')));
      await t.tap(find.byKey(const Key('prayer_maghrib')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(saved(s).countOn(_today), 3);
      expect(find.text('3/5'), findsOneWidget);
    });

    testWidgets('the week: today and yesterday can be fixed, older days not',
        (t) async {
      final s = _Settings();
      var log = const PrayerLog().toggle(_today, Prayer.fajr);
      for (final p in Prayer.values) {
        log = log.toggle(DateTime(2026, 12, 11), p);
      }
      s.data[PrayerLog.key(5)] = log.encode();
      await pumpHome(t, age: 10, settings: s);
      await tap(t, 'open_prayer_week');
      await t.pump(const Duration(milliseconds: 400));

      expect(find.text('صلواتي هذا الأسبوع'), findsOneWidget);
      expect(find.text('6 صلوات هذا الأسبوع'), findsOneWidget);
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('أمس'), findsOneWidget);
      expect(find.text('السبت'), findsOneWidget); // ١٢ ديسمبر
      expect(find.text('الثلاثاء'), findsOneWidget); // ٨ ديسمبر
      expect(find.bySemanticsLabel('أمس: العشاء'), findsOneWidget);
      // وما لا يُصحَّح أهدأ لونًا.
      double strength(String day) =>
          t.renderObject<RenderParagraph>(find.text(day)).text.style!.color!.a;
      expect(strength('اليوم'), 1);
      expect(strength('أمس'), 1);
      expect(strength('السبت'), lessThan(0.9));

      await tap(t, 'prayer_2026-12-13_isha');
      expect(saved(s).done(DateTime(2026, 12, 13), Prayer.isha), isTrue);
      expect(find.text('7 صلوات هذا الأسبوع'), findsOneWidget);

      await tap(t, 'prayer_2026-12-11_fajr');
      expect(saved(s).fullOn(DateTime(2026, 12, 11)), isTrue,
          reason: 'older days are read-only');
      expect(find.text('7 صلوات هذا الأسبوع'), findsOneWidget);
    });

    Future<void> pumpReport(WidgetTester t,
        {required int age, required _Settings s}) async {
      await t.pumpWidget(ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(s)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
                body: ListView(children: [PrayerReportCard(child: _kid(age))])),
          ),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
    }

    testWidgets('the parent report shows each prayer across the week',
        (t) async {
      final s = _Settings();
      await pumpReport(t, age: 6, s: s);
      expect(find.byKey(const Key('report_prayers')), findsNothing);

      await pumpReport(t, age: 9, s: s);
      expect(find.byKey(const Key('report_prayers_empty')), findsOneWidget);

      final log = const PrayerLog()
          .toggle(_today, Prayer.fajr)
          .toggle(DateTime(2026, 12, 12), Prayer.fajr)
          .toggle(DateTime(2026, 12, 12), Prayer.isha);
      s.data[PrayerLog.key(5)] = log.encode();
      await t.pumpWidget(const SizedBox());
      await pumpReport(t, age: 9, s: s);
      expect(find.text('آخر سبعة أيام: 3 صلوات'), findsOneWidget);
      expect(find.bySemanticsLabel('الفجر: 2 من 7 أيام'), findsOneWidget);
      expect(find.bySemanticsLabel('العشاء: 1 من 7 أيام'), findsOneWidget);
      expect(find.bySemanticsLabel('الظهر: 0 من 7 أيام'), findsOneWidget);
    });

    group('the text size', () {
      setUpAll(loadAppFont);
      for (final (where, table) in [
        ('the report', ListView(children: [PrayerReportCard(child: _kid(9))])),
        ('the week', const PrayerWeekScreen()),
      ]) {
        testWidgets('in $where the prayers grow with the text on every day',
            (t) async {
          t.view.physicalSize = const Size(360, 640);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          // حجم أسماء الصلوات حين يكون «اليوم» كل يوم من أيام الأسبوع.
          Future<Set<String>> sizes(double text) async {
            final out = <String>{};
            for (var day = 7; day < 14; day++) {
              final today = DateTime(2026, 12, day, 18);
              PrayerClock.now = () => today;
              final s = _Settings();
              s.data[PrayerLog.key(5)] =
                  const PrayerLog().toggle(today, Prayer.fajr).encode();
              await t.pumpWidget(ProviderScope(
                key: UniqueKey(),
                overrides: [
                  selectedChildProvider.overrideWith((_) async => _kid(9)),
                  selectedChildIdProvider.overrideWith((_) => 5),
                  settingsRepositoryProvider.overrideWithValue(s),
                ],
                child: MaterialApp(
                  theme: AppTheme.light(),
                  home: MediaQuery(
                    data: MediaQueryData(
                        size: const Size(360, 640),
                        textScaler: AppTextScaler(TextScaler.linear(text))),
                    child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Scaffold(body: table)),
                  ),
                ),
              ));
              await t.pump();
              await t.pump(const Duration(seconds: 1));
              final shown = textSizes(t);
              out.addAll([
                for (final p in Prayer.values)
                  shown[p.label]!.toStringAsFixed(1)
              ]);
            }
            return out;
          }

          final usual = await sizes(1), large = await sizes(2);
          expect((usual.length, large.length), (1, 1), reason: '$usual $large');
          expect(double.parse(large.single),
              greaterThan(double.parse(usual.single) * 1.15));
        });
      }
    });
  });
}
