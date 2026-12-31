import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/content_pause_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/hadith.dart';
import 'package:buraq/domain/hijri.dart';
import 'package:buraq/domain/occasions.dart';
import 'package:buraq/features/occasions/occasion_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Settings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

List<Map<String, dynamic>> _raw() => (jsonDecode(
            File('assets/content/occasions/occasions.json').readAsStringSync())
        as List<dynamic>)
    .cast<Map<String, dynamic>>();

/// مناسبات التطبيق كما هي (اعتمدها المراجع الشرعي: ورقة المراجعة 10).
List<Occasion> _all() => [for (final j in _raw()) Occasion.fromJson(j)];

/// نفس المناسبات كأنها مسودات لم يوافق عليها المراجع بعد (لاختبار أن
/// المسودات لا تصل للطفل).
List<Occasion> _drafts() => [
      for (final j in _raw())
        Occasion.fromJson({...j, 'content_verified': false}),
    ];

Occasion? _on(DateTime d, {int offset = 0}) =>
    OccasionCalendar.active(_all(), OccasionCalendar.today(offset, d));

Child _kid(int age) => Child(
    id: 7,
    nickname: 'مريم',
    avatar: 'star',
    birthYear: DateTime.now().year - age,
    birthMonth: 1);

void main() {
  group('occasions data', () {
    test('every occasion is complete and its hadith are saved in the app', () {
      final all = _all();
      expect(all.map((o) => o.id).toSet(),
          {'eid_fitr', 'dhul_hijjah_10', 'arafah', 'eid_adha', 'ashura'});
      for (final o in all) {
        expect(o.sourceType, 'sahih_sunnah', reason: o.id);
        expect(o.bands.contains(AgeBand.buraem), isFalse, reason: o.id);
        expect(emojiAsset(o.emoji), isNotNull, reason: o.emoji);
        for (final d in o.deeds) {
          expect(emojiAsset(d.emoji), isNotNull, reason: '${o.id}: ${d.emoji}');
        }
        for (final id in o.hadith) {
          final f = File('assets/content/hadith/$id.json');
          expect(f.existsSync(), isTrue, reason: id);
          final h = Hadith.fromJsonString(f.readAsStringSync());
          expect(h.url, startsWith('https://sunnah.com/'));
          expect(o.sourceNote, contains('${h.number}'), reason: o.id);
        }
      }
    });

    test('the reviewer approved every occasion (review sheet 10)', () {
      for (final o in _all()) {
        expect(o.contentVerified, isTrue, reason: o.id);
        expect(o.sourceNote, contains('ورقة المراجعة 10'), reason: o.id);
        expect(o.sourceNote, isNot(contains('مسودة')), reason: o.id);
      }
    });

    test('drafts stay hidden from every child until the reviewer approves', () {
      for (final o in _drafts()) {
        for (final b in AgeBand.values) {
          expect(o.visibleFor(b), isFalse, reason: '${o.id} ${b.name}');
        }
      }
      for (final o in _all()) {
        for (final b in AgeBand.values) {
          expect(o.visibleFor(b), o.bands.contains(b), reason: o.id);
        }
      }
      expect(_all().first.visibleFor(AgeBand.atfal), isTrue);
      expect(_all().first.visibleFor(AgeBand.buraem), isFalse);
    });

    test('occasions never overlap in the Hijri year', () {
      final all = _all();
      for (var m = 1; m <= 12; m++) {
        for (var d = 1; d <= 30; d++) {
          final h = HijriDate(1448, m, d);
          expect(all.where((o) => o.covers(h)).length, lessThan(2),
              reason: '$m/$d');
        }
      }
    });

    test('a broken occasion is refused', () {
      final j = _raw().first;
      expect(
          () => Occasion.fromJson({...j, 'deeds': []}), throwsFormatException);
      expect(
          () => Occasion.fromJson({...j, 'hadith': []}), throwsFormatException);
      expect(
          () => Occasion.fromJson({
                ...j,
                'hijri': {'month': 13, 'from': 1}
              }),
          throwsFormatException);
      expect(() => Occasion.fromJson({...j, 'kind': 'party'}),
          throwsFormatException);
    });
  });

  group('the Umm al-Qura calendar', () {
    test('each occasion arrives on its days (1448 and 1449)', () {
      expect(_on(DateTime(2026, 12, 14)), isNull, reason: '5 Rajab 1448');
      expect(HijriDate.of(DateTime(2026, 12, 14))!.label, '5 رجب 1448');

      final fitr = _on(DateTime(2027, 3, 9))!;
      expect(fitr.id, 'eid_fitr');
      expect(
          fitr.dayLine(HijriDate.of(DateTime(2027, 3, 9))!), 'أول أيام العيد');
      expect(fitr.dayLine(HijriDate.of(DateTime(2027, 3, 11))!),
          'ثالث أيام العيد');
      expect(_on(DateTime(2027, 3, 8)), isNull, reason: 'still Ramadan');
      expect(_on(DateTime(2027, 3, 12)), isNull);

      final ten = _on(DateTime(2027, 5, 9))!;
      expect(ten.id, 'dhul_hijjah_10');
      expect(ten.dayLine(HijriDate.of(DateTime(2027, 5, 9))!),
          'اليوم 3 من ذي الحجة');
      expect(_on(DateTime(2027, 5, 15))!.id, 'arafah');
      final adha = _on(DateTime(2027, 5, 16))!;
      expect(adha.id, 'eid_adha');
      expect(adha.dayLine(HijriDate.of(DateTime(2027, 5, 19))!),
          'رابع أيام العيد');
      expect(_on(DateTime(2027, 5, 20)), isNull);

      final eve = _on(DateTime(2027, 6, 14))!;
      expect(eve.id, 'ashura');
      expect(eve.dayLine(HijriDate.of(DateTime(2027, 6, 14))!),
          'غدًا إن شاء الله');
      expect(eve.dayLine(HijriDate.of(DateTime(2027, 6, 15))!), 'اليوم');
      expect(_on(DateTime(2027, 6, 16)), isNull);

      // السنة التالية تتقدّم وحدها: عيد الفطر 1449 = 26 فبراير 2028.
      expect(_on(DateTime(2028, 2, 26))!.id, 'eid_fitr');
    });

    test('a parent can move the calendar one day for their country', () {
      // في بلد يتأخر يومًا: 9 مارس ما زال رمضان، والعيد 10 مارس.
      expect(_on(DateTime(2027, 3, 9), offset: -1), isNull);
      expect(_on(DateTime(2027, 3, 10), offset: -1)!.id, 'eid_fitr');
      expect(_on(DateTime(2027, 5, 14), offset: 1)!.id, 'arafah');

      final fitr = _all().first;
      final d = fitr.datesIn(1448)!;
      expect((d.first, d.last), (DateTime(2027, 3, 9), DateTime(2027, 3, 11)));
      final late = fitr.datesIn(1448, offset: -1)!;
      expect(late.first, DateTime(2027, 3, 10));

      expect(OccasionCalendar.parseOffset(null), 0);
      expect(OccasionCalendar.parseOffset('-1'), -1);
      expect(OccasionCalendar.parseOffset('5'), 1);
      expect(OccasionCalendar.parseOffset('x'), 0);
    });
  });

  group('occasion log', () {
    test('marks deeds per occasion and Hijri year, and keeps two years', () {
      var log = OccasionLog.empty
          .toggle('eid_fitr', 1448, 0)
          .toggle('eid_fitr', 1448, 3)
          .toggle('ashura', 1449, 1);
      expect(log.countOf('eid_fitr', 1448), 2);
      expect(log.done('eid_fitr', 1448, 3), isTrue);
      expect(log.done('eid_fitr', 1449, 3), isFalse, reason: 'a new year');
      log = log.toggle('eid_fitr', 1448, 0).toggle('eid_fitr', 1448, 3);
      expect(log.countOf('eid_fitr', 1448), 0);
      expect(log.marks.containsKey('eid_fitr_1448'), isFalse);

      final raw = OccasionLog.empty
          .toggle('eid_fitr', 1446, 0)
          .toggle('eid_fitr', 1447, 1)
          .toggle('arafah', 1448, 2)
          .encode();
      final back = OccasionLog.decode(raw, year: 1448);
      expect(back.marks.keys.toSet(), {'eid_fitr_1447', 'arafah_1448'});
      expect(OccasionLog.decode('not json', year: 1448).marks, isEmpty);
      expect(
          OccasionLog.decode('{"o":{"eid_fitr_1448":"x","../_1448":3}}',
                  year: 1448)
              .marks,
          isEmpty);
    });
  });

  group('occasion screens', () {
    setUp(() {
      OccasionCalendar.now = () => DateTime(2027, 3, 9, 10);
      // تحميل لم يكتمل في اختبار سابق لا يبقى معلّقًا في ذاكرة الملفات.
      rootBundle.clear();
    });
    tearDown(() => OccasionCalendar.now = DateTime.now);

    /// تحميل الملفات في الاختبار قراءة حقيقية من القرص، فننتظرها بوقت حقيقي.
    Future<void> settle(WidgetTester t, [Finder? until]) async {
      for (var i = 0; i < 40; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await t.pump(const Duration(milliseconds: 50));
        if (until == null ? i >= 3 : until.evaluate().isNotEmpty) break;
      }
    }

    Future<_Settings> pump(WidgetTester t,
        {int age = 9,
        List<Occasion>? occasions,
        String start = '/',
        _Settings? settings}) async {
      t.view.physicalSize = const Size(1080, 9600);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final s = settings ?? _Settings();
      final kid = _kid(age);
      final router = GoRouter(initialLocation: start, routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(
                body: ListView(
                    padding: const EdgeInsets.all(16),
                    children: const [OccasionCard()]))),
        GoRoute(
            path: '/occasion/:id',
            builder: (_, st) => OccasionScreen(id: st.pathParameters['id']!)),
        GoRoute(
            path: '/parent/occasions',
            builder: (_, __) => const OccasionsReviewScreen()),
        GoRoute(
            path: '/parent/occasion/:id',
            builder: (_, st) =>
                OccasionScreen(id: st.pathParameters['id']!, preview: true)),
        GoRoute(
            path: '/story/:id',
            builder: (_, st) => Text('story ${st.pathParameters['id']}',
                key: const Key('story'))),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid),
          selectedChildIdProvider.overrideWith((_) => kid.id),
          settingsRepositoryProvider.overrideWithValue(s),
          if (occasions != null)
            allOccasionsProvider.overrideWith((_) async => occasions),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, c) =>
              Directionality(textDirection: TextDirection.rtl, child: c!),
        ),
      ));
      await settle(t);
      return s;
    }

    Future<void> tap(WidgetTester t, String key) async {
      await settle(t, find.byKey(Key(key)));
      await t.ensureVisible(find.byKey(Key(key)));
      await t.tap(find.byKey(Key(key)));
      await settle(t);
    }

    testWidgets('drafts never reach the home, even on Eid', (t) async {
      await pump(t, occasions: _drafts());
      expect(find.byKey(const Key('occasion_card')), findsNothing);
    });

    testWidgets('a child cannot open a draft by its link', (t) async {
      await pump(t, start: '/occasion/eid_fitr', occasions: _drafts());
      await settle(t, find.byKey(const Key('occasion_unavailable')));
      expect(find.byKey(const Key('occasion_unavailable')), findsOneWidget);
      expect(find.byKey(const Key('occasion_intro')), findsNothing);
    });

    testWidgets('after approval: the Eid card opens the page and deeds stay',
        (t) async {
      // ملفات التطبيق نفسها، بلا بدائل: المناسبات معتمدة فتصل للطفل.
      final s = await pump(t);
      await settle(t, find.byKey(const Key('occasion_card')));
      expect(find.byKey(const Key('occasion_card')), findsOneWidget);
      expect(find.text('عيد الفطر'), findsOneWidget);
      expect(find.text('أول أيام العيد · 1 شوّال'), findsOneWidget);
      expect(find.text('0/6'), findsOneWidget);

      await tap(t, 'open_occasion');
      await settle(t, find.textContaining('حَتَّى يَأْكُلَ تَمَرَاتٍ'));
      expect(find.byKey(const Key('occasion_intro')), findsOneWidget);
      for (final id in ['bukhari_953', 'bukhari_986', 'bukhari_952']) {
        expect(find.byKey(Key('occasion_hadith_$id')), findsOneWidget);
      }
      expect(find.textContaining('حَتَّى يَأْكُلَ تَمَرَاتٍ'), findsOneWidget);

      await tap(t, 'occasion_deed_0');
      expect(find.text('1 من 6'), findsOneWidget);
      final log = OccasionLog.decode(s.data[OccasionLog.key(7)], year: 1448);
      expect(log.done('eid_fitr', 1448, 0), isTrue);

      for (var i = 1; i < 6; i++) {
        await tap(t, 'occasion_deed_$i');
      }
      expect(find.text('6 من 6'), findsOneWidget);
      expect(find.byKey(const Key('occasion_all_done')), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
    });

    testWidgets('the card is for 5 and up, and a paused occasion hides',
        (t) async {
      await pump(t, age: 3, occasions: _all());
      expect(find.byKey(const Key('occasion_card')), findsNothing);

      await t.pumpWidget(const SizedBox());
      final s = _Settings()
        ..data[ContentPauseRepository.key] = jsonEncode({
          'occasions_off': ['eid_fitr']
        });
      await pump(t, occasions: _all(), settings: s);
      expect(find.byKey(const Key('occasion_card')), findsNothing);
    });

    // القصتان من ورقة المراجعة 16.
    testWidgets('Ashura links its approved story for the child', (t) async {
      OccasionCalendar.now = () => DateTime(2027, 6, 15, 9);
      await pump(t, occasions: _all());
      await settle(t, find.byKey(const Key('occasion_card')));
      expect(find.text('يوم عاشوراء'), findsOneWidget);
      expect(find.text('اليوم · 10 محرّم'), findsOneWidget);
      await tap(t, 'open_occasion');
      await tap(t, 'occasion_story');
      expect(find.text('story s_musa_sea'), findsOneWidget);
    });

    testWidgets('and so do the ten days of Dhul Hijja', (t) async {
      OccasionCalendar.now = () => DateTime(2027, 5, 10, 9);
      await pump(t, occasions: _all());
      await settle(t, find.byKey(const Key('occasion_card')));
      expect(find.text('العشر الأوائل من ذي الحجة'), findsOneWidget);
      await tap(t, 'open_occasion');
      await tap(t, 'occasion_story');
      expect(find.text('story s_kaaba'), findsOneWidget);
    });

    testWidgets('the parent picks the Hijri date of their country', (t) async {
      OccasionCalendar.now = () => DateTime(2026, 12, 14, 10);
      final s = _Settings();
      await t.pumpWidget(ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(s)],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Column(children: [
                Text('offset ${ref.watch(hijriOffsetProvider).valueOrNull}',
                    key: const Key('offset')),
                TextButton(
                    key: const Key('pick'),
                    onPressed: () => pickHijriOffset(context, ref),
                    child: const Text('pick')),
              ]),
            ),
          ),
        ),
      ));
      await settle(t, find.text('offset 0'));
      await t.tap(find.byKey(const Key('pick')));
      await settle(t, find.byKey(const Key('hijri_offset_-1')));
      expect(find.text('5 رجب 1448 (تقويم أم القرى)'), findsOneWidget);
      expect(find.text('4 رجب 1448'), findsOneWidget);
      expect(find.text('6 رجب 1448'), findsOneWidget);
      await t.tap(find.byKey(const Key('hijri_offset_-1')));
      await settle(t, find.text('offset -1'));
      expect(s.data[OccasionCalendar.settingKey], '-1');
      expect(find.text('offset -1'), findsOneWidget);
    });

    testWidgets('the reviewer sees every occasion with its coming dates',
        (t) async {
      OccasionCalendar.now = () => DateTime(2026, 12, 14, 10);
      final s = await pump(t, start: '/parent/occasions');
      await settle(t, find.byKey(const Key('occasion_status_ashura')));
      for (final id in [
        'eid_fitr',
        'dhul_hijjah_10',
        'arafah',
        'eid_adha',
        'ashura'
      ]) {
        expect(find.byKey(Key('occasion_status_$id')), findsOneWidget);
      }
      expect(find.text('معتمدة'), findsNWidgets(5));
      expect(find.text('مسودة'), findsNothing);
      expect(find.text('1–3 شوّال 1448: 9 مارس 2027 – 11 مارس 2027'),
          findsOneWidget);
      expect(find.text('9 ذو الحجة 1448: 15 مايو 2027'), findsOneWidget);
      expect(find.text('9–10 محرّم 1449: 14 يونيو 2027 – 15 يونيو 2027'),
          findsOneWidget);

      await tap(t, 'review_occasion_arafah');
      expect(find.byKey(const Key('occasion_preview_note')), findsOneWidget);
      expect(find.textContaining('معاينة المراجع: معتمدة'), findsOneWidget);
      expect(
          find.byKey(const Key('occasion_hadith_muslim_1162')), findsOneWidget);
      expect(find.text('9 ذو الحجة'), findsOneWidget);
      await tap(t, 'occasion_deed_0');
      expect(find.text('1 من 4'), findsOneWidget);
      expect(s.data[OccasionLog.key(7)], isNull, reason: 'preview only');
    });

    testWidgets('a new draft is marked as a draft for the reviewer', (t) async {
      OccasionCalendar.now = () => DateTime(2026, 12, 14, 10);
      final mixed = [_drafts().first, ..._all().skip(1)];
      await pump(t, start: '/parent/occasions', occasions: mixed);
      await settle(t, find.byKey(const Key('occasion_status_ashura')));
      expect(find.text('مسودة'), findsOneWidget);
      expect(find.text('معتمدة'), findsNWidgets(4));
      await tap(t, 'review_occasion_eid_fitr');
      expect(find.textContaining('معاينة المراجع: مسودة'), findsOneWidget);
    });
  });
}
