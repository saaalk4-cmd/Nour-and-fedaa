import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/core/widgets/when_ready.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/content_catalog.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/arabic_fold.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/parent/change_pin_screen.dart';
import 'package:buraq/features/parent/content_sources_screen.dart';
import 'package:buraq/features/parent/parents_corner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/app_font.dart';

Future<void> _type(WidgetTester t, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(
        find.descendant(of: find.byType(PinEntry), matching: find.text(d)));
    await t.pump();
  }
  await t.pump();
}

class _MemSettings extends SettingsRepository {
  _MemSettings(this.pin);
  String pin;
  @override
  Future<bool> verifyPin(String p) async => p == pin;
  @override
  Future<Duration> pinWait() async => Duration.zero;
  @override
  Future<void> setPin(String p) async => pin = p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadAppFont();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_test').path);
    await AppDatabase.instance.close();
  });

  test('catalog lists bundled lessons and level checks from assets', () async {
    final list = await ContentCatalog().entries();
    expect(list.any((e) => e.title.contains('الفاتحة')), isTrue);
    expect(list.where((e) => e.title.startsWith('اختبار المستوى')).length, 3);
    expect(list.every((e) => e.sourceTypes.isNotEmpty), isTrue);
    // البراعم وحدها روجعت حتى الآن.
    expect(list.any((e) => e.verified), isTrue);
    expect(list.any((e) => !e.verified), isTrue);
    // لا أسماء ملفات ولا أدوات ولا رموز دروس في كلام يقرؤه ولي الأمر.
    for (final e in list) {
      for (final s in e.sources) {
        expect(
            s,
            isNot(
                matches(RegExp(r'assets/|tool/|\.py|\.json|content/|[a-z]_'))),
            reason: e.title);
        expect(s, isNot(contains('صاحب المشروع')), reason: e.title);
        expect(s, isNotEmpty, reason: e.title);
        // «تمت المراجعة» و«تحتاج مراجعة» لا تجتمعان على بطاقة واحدة.
        if (e.verified) {
          expect(s, isNot(contains('تحتاج مراجعة')), reason: e.title);
        }
      }
    }
    // ما لم يُراجع مذكور بالضبط: لا محتوى ديني كتبناه ينتظر المراجع.
    final waiting = {
      for (final e in list)
        if (!e.verified) e.waiting
    };
    expect(waiting, {
      'تلاوة من المصحف كما هو',
      'لغة عربية بلا محتوى ديني',
    });
    // أسئلة الاختبار من الدروس، فمراجعته مراجعتها: للأطفال أسئلة عقيدة وصلاة
    // معتمدة، ولمن أكبر لغة وحدها.
    final checks = {
      for (final e in list)
        if (e.title.startsWith('اختبار المستوى')) e.title.split(' – ').last: e
    };
    expect(checks['الأطفال']!.verified, isTrue);
    expect(checks['الأطفال']!.sources.single, contains('«أركان الإسلام»'));
    for (final older in ['الناشئة', 'المراهقون']) {
      expect(checks[older]!.sourceTypes, {'educational'}, reason: older);
      expect(checks[older]!.waiting, 'لغة عربية بلا محتوى ديني', reason: older);
    }
    expect(
        list.where((e) => e.verified).every((e) => e.waiting == null), isTrue);
  });

  test('the voice line says what the lesson file really has', () async {
    Future<String> line(String id) async =>
        ContentCatalog.voiceOf(Lesson.fromJsonString(
            File('assets/content/lessons/$id.json').readAsStringSync()));
    const quran = 'تلاوة الشيخ محمد أيوب (مجمع الملك فهد)';
    const voiced = 'الكلام مسجَّل (مولَّد بـ ElevenLabs)';
    // كل أسئلته بصوت، ثم درس براعم له مقطع واحد، ثم سورة وحدها.
    expect(await line('a2_ar_05'), voiced);
    expect(await line('t_adab_food'), voiced);
    expect(await line('a2_s001_q'), quran);
    expect(await line('ay_s008_q'), '$quran • $voiced');
    // بعض أسئلته فقط، ثم ما لم يُسجَّل منه شيء.
    expect(await line('a2_s009_t'), startsWith('بعض الكلام مسجَّل ('));
    expect(await line('a2_ar_01'), 'الكلام لم يُسجَّل بعد');
    expect(await line('fq_m_01'), '$quran • الكلام لم يُسجَّل بعد');
  });

  test('project files and tools are left out of what parents read', () {
    expect(
        forParents('نص الحديث من assets/content/hadith (مطابق لـ sunnah.com)، '
            'والأسئلة من نصه.'),
        'نص الحديث (مطابق لـ sunnah.com)، والأسئلة من نصه.');
    expect(forParents('بلا محتوى ديني. يولّده tool/gen_atfal_year.py.'),
        'بلا محتوى ديني.');
    expect(forParents('كما هو في assets/content/tafsir، والشرح لا يزيد عليه.'),
        'كما هو، والشرح لا يزيد عليه.');
    expect(forParents('صحيح البخاري 8'), 'صحيح البخاري 8');
    expect(
        forParents('مراجعة: أسئلة مأخوذة كما هي من دروس متوافق عليها: '
            'a2_s002_f، a2_ar_01.'),
        'مراجعة: أسئلة مأخوذة كما هي من دروس متوافق عليها.');
    expect(forParents('من درس «صلواتي الخمس» المتوافق عليه (a_salah_five).'),
        'من درس «صلواتي الخمس» المتوافق عليه.');
    expect(forParents('الترخيص مؤكَّد بقرار صاحب المشروع (27 نوفمبر 2026).'),
        'الترخيص مؤكَّد بقرار فريق براق (27 نوفمبر 2026).');
  });

  test('the summary counts what was reviewed and what is left', () {
    SourceEntry entry({String? waiting, bool lesson = true}) => SourceEntry(
          title: 'x',
          sourceTypes: const {'quran'},
          sources: const {},
          verified: waiting == null,
          waiting: waiting,
          audioStatus: lesson ? 'موجود' : null,
        );
    expect(
        reviewSummary([entry(), entry()]), 'الدروس التي تمت مراجعتها: 2 من 2.');
    expect(
        reviewSummary([
          entry(),
          entry(waiting: 'لغة'),
          entry(waiting: 'لغة'),
          entry(waiting: 'لغة', lesson: false),
        ]),
        'الدروس التي تمت مراجعتها: 1 من 3. الباقي: لغة (2).',
        reason: 'اختبار المستوى ليس درسًا، والمجموع مجموع الدروس');
  });

  test('search ignores tashkeel, hamza, taa marbuta and alef maqsura', () {
    expect(foldArabic('  الإِخْلاص '), foldArabic('الاخلاص'));
    expect(foldArabic('الصلاة'), foldArabic('الصلاه'));
    expect(foldArabic('الأعلى'), foldArabic('الاعلي'));
    expect(foldArabic('ElevenLabs'), 'elevenlabs');
  });

  Future<void> phone(WidgetTester t, Widget home,
      [List<Override> overrides = const []]) async {
    t.view.physicalSize = const Size(720, 1480);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(textDirection: TextDirection.rtl, child: home),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  /// صفحة «قسم الوالدين» وبياناتها لم تصل: لا تنتظرها طويلًا.
  Future<void> corner(WidgetTester t) async {
    await phone(t, const ParentsCornerScreen());
    await t.pump(WhenReady.usual);
  }

  testWidgets('says what a child writes stays on this phone', (t) async {
    await corner(t);
    final summary = find.byKey(const Key('privacy_summary'));
    await t.scrollUntilVisible(summary, 300,
        scrollable: find.byType(Scrollable).first);
    final local = t
        .widget<Text>(summary)
        .data!
        .split('\n')
        .singleWhere((l) => l.contains('على هذا الهاتف فقط'));
    for (final what in ['سمّعني', 'دفتره', 'أسئلته لك وردودك']) {
      expect(local, contains(what));
    }
  });

  testWidgets('settings come first in the parents corner, no scrolling needed',
      (t) async {
    await corner(t);
    expect(find.text('قسم الوالدين'), findsOneWidget);
    for (final key in [
      'offline_quran_tile',
      'change_pin_tile',
      'ramadan_start_tile',
      'hijri_offset_tile',
    ]) {
      expect(find.byKey(Key(key)).hitTestable(), findsOneWidget, reason: key);
    }
    // وما بعدها قريب: صفحة قصيرة لا سجل بألف سطر.
    final page = t.state<ScrollableState>(find.byType(Scrollable).first);
    expect(page.position.maxScrollExtent, lessThan(3 * 740));
    await t.scrollUntilVisible(
        find.byKey(const Key('occasion_drafts_tile')), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('occasion_drafts_tile')), findsOneWidget);
  });

  testWidgets('the last line says which version is on the phone', (t) async {
    // هاتف لا يقول إصدار التطبيق: لا سطر ناقصًا، والصفحة كما هي.
    await corner(t);
    final last = find.byKey(const Key('occasion_drafts_tile'));
    final version = find.byKey(const Key('app_version'));
    Future<void> toTheEnd() async {
      await t.scrollUntilVisible(last, 300,
          scrollable: find.byType(Scrollable).first);
      final page = t.state<ScrollableState>(find.byType(Scrollable).first);
      page.position.jumpTo(page.position.maxScrollExtent);
      await t.pump();
    }

    await toTheEnd();
    expect(version, findsNothing);

    PackageInfo.setMockInitialValues(
        appName: 'براق',
        packageName: 'com.buraq.buraq',
        version: '0.1.455',
        buildNumber: '2455',
        buildSignature: '');
    await t.pumpWidget(const SizedBox());
    await corner(t);
    await toTheEnd();
    expect(t.widget<Text>(version).data, 'الإصدار 0.1.455');
    expect(t.getTopLeft(version).dy, greaterThan(t.getBottomLeft(last).dy));
  });

  testWidgets('the sources page builds only what is on screen, and finds',
      (t) async {
    final entries = (await t.runAsync(() => ContentCatalog().entries()))!;
    await phone(t, const ContentSourcesScreen(),
        [contentCatalogProvider.overrideWith((_) async => entries)]);
    String count() =>
        t.widget<Text>(find.byKey(const Key('sources_count'))).data!;

    expect(t.widget<Text>(find.byKey(const Key('sources_summary'))).data,
        reviewSummary(entries));
    expect(entries.length, greaterThan(1300));
    expect(count(), 'المعروض: ${entries.length}');
    expect(find.byType(Card).evaluate().length, lessThan(30));

    // «الاخلاص» بلا همزة تجد دروس «الإخلاص».
    await t.enterText(find.byKey(const Key('sources_search')), 'الاخلاص');
    await t.pump();
    final found = entries.where((e) => e.title.contains('الإخلاص')).length;
    expect(found, greaterThan(0));
    expect(int.parse(count().split(' ').last), greaterThanOrEqualTo(found));
    expect(int.parse(count().split(' ').last), lessThan(entries.length ~/ 4));
    expect(find.textContaining('الإخلاص'), findsWidgets);

    await t.enterText(find.byKey(const Key('sources_search')), 'زقزقزق');
    await t.pump();
    expect(count(), 'لا نتائج');
    expect(find.byType(Card), findsNothing);

    // التصفية بالحالة: اختبار الأطفال معتمد، وما بعده لغة.
    await t.enterText(
        find.byKey(const Key('sources_search')), 'اختبار المستوى');
    await t.tap(find.byKey(const Key('sources_waiting')));
    await t.pump();
    expect(count(), 'المعروض: 2');
    expect(find.text('تمت المراجعة'), findsOneWidget, reason: 'الزر وحده');
    await t.tap(find.byKey(const Key('sources_reviewed')));
    await t.pump();
    expect(count(), 'المعروض: 1');
    expect(find.text('اختبار المستوى – الأطفال'), findsOneWidget);
  });

  testWidgets('change pin: wrong current is refused, then full change works',
      (t) async {
    final mem = _MemSettings('1234');
    await t.pumpWidget(ProviderScope(
      overrides: [settingsRepositoryProvider.overrideWithValue(mem)],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: ChangePinScreen()),
      ),
    ));
    await t.pumpAndSettle();

    await _type(t, '9999');
    await t.pumpAndSettle();
    expect(find.text('الرمز الحالي غير صحيح'), findsOneWidget);

    await _type(t, '1234');
    await t.pumpAndSettle();
    expect(find.text('اختر رمزًا جديدًا'), findsOneWidget);

    await _type(t, '5555');
    await t.pumpAndSettle();
    expect(find.text('أعد إدخال الرمز الجديد'), findsOneWidget);
    await _type(t, '5555');
    await t.pumpAndSettle();
    expect(mem.pin, '5555');
  });

  testWidgets('change pin: mismatched confirmation keeps the old pin',
      (t) async {
    final mem = _MemSettings('1234');
    await t.pumpWidget(ProviderScope(
      overrides: [settingsRepositoryProvider.overrideWithValue(mem)],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: ChangePinScreen()),
      ),
    ));
    await _type(t, '1234');
    await t.pumpAndSettle();
    await _type(t, '5555');
    await t.pumpAndSettle();
    await _type(t, '6666');
    await t.pumpAndSettle();
    expect(mem.pin, '1234');
    expect(find.text('الرمزان غير متطابقين، حاول من جديد'), findsOneWidget);
  });
}
