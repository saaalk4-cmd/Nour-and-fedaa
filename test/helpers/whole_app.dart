/// التطبيق كله كما هو على هاتف طفل: بقاعدة بيانات حقيقية وشاشاته كلها، والقارئ
/// والميكروفون والصوت وحدها بديلة. لما يجري بين الشاشات، لا في شاشة وحدها.
library;

import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:buraq/app.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/friday.dart';
import 'package:buraq/domain/occasions.dart';
import 'package:buraq/domain/ramadan.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app_font.dart';
import 'fake_listening.dart';
import 'fake_phone_audio.dart';

List<Map<String, dynamic>> _editions(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map)['data'] as List)
        .cast<Map<String, dynamic>>();

class _Quran implements QuranSource {
  final _one = parseSurah(112, _editions(112), fatiha: _editions(1));
  @override
  Future<Surah> surah(int number) async => _one;
}

/// هاتف بلا ميكروفون.
class _NoMic implements VoiceRecorder {
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<void> start(String path) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

/// ما استعمله الطفل اليوم، بالثواني. و[ticks]: كم مرة زاده العدّاد.
class TodayUsage extends UsageRepository {
  var today = 0, ticks = 0;

  @override
  Future<void> add(int childId, int seconds, {DateTime? now}) async => ticks++;
  @override
  Future<int> secondsOn(int childId, DateTime day) async => today;
}

/// ما يُحسب الآن من بيانات التطبيق، وما أُعيد حسابه.
class Work extends ProviderObserver {
  final now = <ProviderBase<Object?>>{}, again = <ProviderBase<Object?>>{};

  void _see(ProviderBase<Object?> provider, Object? value) =>
      value is AsyncValue && value.isLoading
          ? now.add(provider)
          : now.remove(provider);

  @override
  void didAddProvider(ProviderBase<Object?> provider, Object? value,
          ProviderContainer container) =>
      _see(provider, value);

  @override
  void didUpdateProvider(ProviderBase<Object?> provider, Object? previousValue,
      Object? newValue, ProviderContainer container) {
    again.add(provider);
    _see(provider, newValue);
  }

  @override
  void didDisposeProvider(
          ProviderBase<Object?> provider, ProviderContainer container) =>
      now.remove(provider);
}

late ProviderContainer app;
late FakePhoneAudio phone;
late TodayUsage usage;
late Work work;

/// رقم الطفل في قاعدة البيانات.
late int child;

/// كل ساعات التطبيق، في وقت واحد.
void setClocks(DateTime t) =>
    DayPart.clock = PrayerClock.now = FridayChallenge.now =
        Ramadan.now = OccasionCalendar.now = goalNow = () => t;

/// أول ما في main: ما يحتاجه [openApp].
void useWholeApp() {
  setUpAll(() async {
    await loadAppFont();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // مكتبة الصوت تبدأ مرة واحدة. لو بدأت داخل اختبار لانتظرها ما بعده بلا نهاية.
    FakePhoneAudio();
    await AudioPlayer.global.ensureInitialized();
  });

  setUp(() {
    final day = DayPart.clock, friday = FridayChallenge.now;
    addTearDown(() {
      DayPart.clock = day;
      FridayChallenge.now = friday;
      PrayerClock.now =
          Ramadan.now = OccasionCalendar.now = goalNow = DateTime.now;
    });
  });
}

/// حتى يصحّ [what]: قراءة قاعدة البيانات والملفات حقيقية.
Future<void> until(WidgetTester t, bool Function() what,
    {int step = 50}) async {
  for (var i = 0; i < 200 && !what(); i++) {
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
    await t.pump(Duration(milliseconds: step));
  }
}

Future<void> sees(WidgetTester t, Finder what) async {
  await until(t, () => what.evaluate().isNotEmpty);
  expect(what, findsOneWidget);
}

/// حتى ينتهي ما يُحسب ويُحفظ، ويثبت ما على الشاشة.
Future<void> settle(WidgetTester t) {
  var same = 0, last = -1;
  return until(t, () {
    final n = t.allElements.length;
    final waiting = find.byWidgetPredicate(
        (w) => w is CircularProgressIndicator && w.value == null);
    same = n == last && work.now.isEmpty && waiting.evaluate().isEmpty
        ? same + 1
        : 0;
    last = n;
    return same > 3;
  }, step: 300);
}

/// تمرّ دقيقة والتطبيق على الشاشة، فتصير الساعة [to].
Future<void> passes(WidgetTester t, DateTime to) async {
  setClocks(to);
  await t.pump(const Duration(minutes: 1));
}

/// يترك الطفل التطبيق ولا يغلقه، ويعود إليه في [then].
Future<void> comeBack(WidgetTester t, DateTime then) async {
  void become(List<AppLifecycleState> states) =>
      states.forEach(t.binding.handleAppLifecycleStateChanged);
  become(const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);
  setClocks(then);
  become(const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);
  await t.pump();
}

Finder key(String name) => find.byKey(Key(name));

/// ينتقل إلى [path] مباشرة، ولا يبقى تحته شيء.
Future<void> goTo(WidgetTester t, String path) async {
  app.read(routerProvider).go(path);
  await settle(t);
}

/// [path] لطفل عمره [age]، على شاشة تسعها كلها، بعد أن يظهر [shows]. [also]: ما
/// يُبدَّل في هذا الاختبار وحده، كحساب ولي الأمر. و[first]: ما حُفظ قبل أن يُفتح
/// التطبيق.
Future<void> openApp(WidgetTester t, int age, DateTime at,
    {String path = '/home',
    required Finder shows,
    Size screen = const Size(400, 3600),
    int used = 0,
    List<Override> also = const [],
    Future<void> Function()? first}) async {
  setClocks(at);
  t.view.physicalSize = screen;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  rootBundle.clear();
  final dir = Directory.systemTemp.createTempSync('buraq_whole_app');
  phone = FakePhoneAudio();
  usage = TodayUsage()..today = used;
  work = Work();
  app = ProviderContainer(observers: [
    work
  ], overrides: [
    quranSourceProvider.overrideWithValue(_Quran()),
    voiceRecorderProvider.overrideWithValue(_NoMic()),
    recitationStoreProvider
        .overrideWithValue(RecitationStore(baseDir: () async => dir)),
    usageRepositoryProvider.overrideWithValue(usage),
    listeningServiceProvider.overrideWithValue(FakeListeningService()),
    ...also,
  ]);
  addTearDown(app.dispose);
  await t.runAsync(() async {
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(dir.path);
    final settings = app.read(settingsRepositoryProvider);
    await settings.write('account_email', 'parent@example.com');
    await settings.setPin('1234');
    await settings.setDailyLimitMinutes(10);
    child = await app.read(childRepositoryProvider).add(ChildDraft(
        nickname: 'نجمة', birthYear: DateTime.now().year - age, birthMonth: 1));
    await first?.call();
  });
  app.read(selectedChildIdProvider.notifier).state = child;
  await t.pumpWidget(
      UncontrolledProviderScope(container: app, child: const BuraqApp()));
  // يبدأ من الترحيب من لا حساب له، ومن رئيسية الطفل من له حساب.
  await until(
      t,
      () => [find.text('ابدأ'), find.byType(HomeScreen)]
          .any((f) => f.evaluate().isNotEmpty));
  app.read(routerProvider).go(path);
  await sees(t, shows);
  await settle(t);
}

/// آخر ما في الاختبار.
Future<void> closeApp(WidgetTester t) async {
  await settle(t);
  await t.pumpWidget(const SizedBox());
  await settle(t);
  await t.runAsync(() => AppDatabase.instance.close());
  // ما أُهمل وهو يُحسب ثم راقب غيره لا يخرج من الذاكرة، ويُسقط ما حلّ محله.
  expect(
      app
          .getAllProviderElementsInOrder()
          .toSet()
          .difference(app.getAllProviderElements().toSet())
          .map((e) => e.origin),
      isEmpty);
}
