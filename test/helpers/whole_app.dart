/// التطبيق كله كما هو على هاتف طفل: بقاعدة بيانات حقيقية وشاشاته كلها، والقارئ
/// والميكروفون والصوت وحدها بديلة. لما يجري بين الشاشات، لا في شاشة وحدها.
library;

import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:buraq/app.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/core/widgets/first_sight.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/friday.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/occasions.dart';
import 'package:buraq/domain/ramadan.dart';
import 'package:buraq/features/boot/boot_screen.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:buraq/features/lesson/quran_hadith_steps.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
// ignore: depend_on_referenced_packages, implementation_imports
import 'package:sqflite_common/src/mixin/import_mixin.dart'
    show SqfliteDatabaseException, SqfliteInvokeHandler, buildDatabaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app_font.dart';
import 'fake_listening.dart';
import 'fake_phone_audio.dart';
import 'fake_pin.dart';

List<Map<String, dynamic>> _editions(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map)['data'] as List)
        .cast<Map<String, dynamic>>();

/// هل يصل نص السور؟ هاتف جديد بلا إنترنت لم يُحفظ عليه منها شيء.
var internet = true;

class _Quran implements QuranSource {
  final _one = parseSurah(112, _editions(112), fatiha: _editions(1));
  @override
  Future<Surah> surah(int number) async =>
      internet ? _one : throw const SocketException('no internet');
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

/// كم يتأخر كل جواب من قاعدة البيانات: هاتف بطيء، أو جهاز بناء مشغول.
var slowness = Duration.zero;

/// ذاكرة الهاتف: ممتلئة لا يُحفظ فيها شيء ([full])، أو تالفة لا يُقرأ منها أيضًا
/// ([broken]).
enum Storage { works, full, broken }

var storage = Storage.works;

/// كم كتابة بقي لها مكان وهي [Storage.full].
var room = 0;

/// هل يردّ الهاتف [method] بخطأ الآن؟ وبدء عملية وإنهاؤها يبقيان، كما في هاتف
/// ممتلئ حقًّا.
bool _refuses(String method, Object? arguments) {
  bool writes(Object? asked) => switch (asked) {
        {'sql': final String sql} => sql.trimLeft().startsWith(
            RegExp('insert|update|delete|replace', caseSensitive: false)),
        {'operations': final List<Object?> all} => all.any(writes),
        _ => false,
      };
  return switch (storage) {
    Storage.works => false,
    Storage.full => writes(arguments) && --room < 0,
    Storage.broken => writes(arguments) || method == 'query',
  };
}

/// قاعدة البيانات الحقيقية نفسها، ويعرف [Work] ما سُئلت عنه ولم تُجب.
final _disk = buildDatabaseFactory(
    tag: 'whole app',
    invokeMethod: (method, [arguments]) async {
      final asking = work..disk += 1;
      try {
        if (_refuses(method, arguments)) {
          throw SqfliteDatabaseException(
              'database or disk is full (code 13 SQLITE_FULL)', null);
        }
        final answer = await (databaseFactoryFfi as SqfliteInvokeHandler)
            .invokeMethod<Object?>(method, arguments);
        if (slowness > Duration.zero) await Future<void>.delayed(slowness);
        return answer;
      } finally {
        asking.disk -= 1;
      }
    });

/// ما أخّره [WatchedApp.delay] عن الشاشات: حُسب، ولا يُنتظر.
const _heldBack = 'held back';

/// ما يُحسب الآن من بيانات التطبيق، وما أُعيد حسابه، وما يُقرأ من قاعدة البيانات
/// ويُحفظ فيها.
class Work extends ProviderObserver {
  final now = <ProviderBase<Object?>>{}, again = <ProviderBase<Object?>>{};
  var disk = 0;

  bool get isDone => now.isEmpty && disk == 0;

  void _see(ProviderBase<Object?> provider, Object? value) =>
      value is AsyncValue && value.isLoading && provider.name != _heldBack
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

// ignore: subtype_of_sealed_class
/// التطبيق، وما تسأل عنه شاشاته، وما يتأخر عنها. كل ما تراقبه شاشة تسأل عنه
/// [listen].
class WatchedApp extends ProviderContainer {
  WatchedApp({super.overrides, super.observers});

  /// ما سألت عنه الشاشات من بيانات تُنتظر.
  final asked = <ProviderBase<Object?>>{};

  var _late = <ProviderListenable<Object?>>{};
  var _come = StateProvider((_) => true);

  /// لا يصل إلى الشاشات من [late] شيء حتى [arrive]، ولو كان جاهزًا.
  void delay(Set<ProviderBase<Object?>> late) {
    _late = late;
    _come = StateProvider((_) => false);
  }

  void arrive() {
    _late = {};
    read(_come.notifier).state = true;
  }

  @override
  ProviderSubscription<T> listen<T>(ProviderListenable<T> provider,
      void Function(T? previous, T next) listener,
      {bool fireImmediately = false,
      void Function(Object error, StackTrace stackTrace)? onError}) {
    final come = _come;
    final heard = super.listen(
        _late.contains(provider)
            ? Provider.autoDispose<T>((ref) {
                final now = ref.watch(provider);
                return ref.watch(come) ? now : const AsyncLoading<Never>() as T;
              }, name: _heldBack)
            : provider,
        listener,
        fireImmediately: fireImmediately,
        onError: onError);
    if (heard.read() is AsyncValue) {
      asked.add(provider as ProviderBase<Object?>);
    }
    return heard;
  }
}

late WatchedApp app;
late FakePhoneAudio phone;
late FakeScreenPin screenPin;
late TodayUsage usage;
var work = Work();

/// كم بقي على علامة براق قبل أن يفتح آخر مرة.
var opening = Duration.zero;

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
    databaseFactory = _disk;
    // مكتبة الصوت تبدأ مرة واحدة. لو بدأت داخل اختبار لانتظرها ما بعده بلا نهاية.
    FakePhoneAudio();
    await AudioPlayer.global.ensureInitialized();
    PackageInfo.setMockInitialValues(
        appName: 'براق',
        packageName: 'com.buraq.buraq',
        version: '0.1.455',
        buildNumber: '2455',
        buildSignature: '');
  });

  setUp(() {
    internet = true;
    storage = Storage.works;
    room = 0;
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
    same =
        n == last && work.isDone && waiting.evaluate().isEmpty ? same + 1 : 0;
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
/// التطبيق. و[opens] يُنادى وهو يُفتح، قبل أن تأتي أول صفحة.
Future<void> openApp(WidgetTester t, int age, DateTime at,
    {String path = '/home',
    String name = 'نجمة',
    required Finder shows,
    Size screen = const Size(400, 3600),
    int used = 0,
    List<Override> also = const [],
    Future<void> Function()? first,
    Future<void> Function()? opens}) async {
  setClocks(at);
  t.view.physicalSize = screen;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  rootBundle.clear();
  final dir = Directory.systemTemp.createTempSync('buraq_whole_app');
  phone = FakePhoneAudio();
  screenPin = FakeScreenPin();
  usage = TodayUsage()..today = used;
  work = Work();
  app = WatchedApp(observers: [
    work
  ], overrides: [
    quranSourceProvider.overrideWithValue(_Quran()),
    voiceRecorderProvider.overrideWithValue(_NoMic()),
    recitationStoreProvider
        .overrideWithValue(RecitationStore(baseDir: () async => dir)),
    usageRepositoryProvider.overrideWithValue(usage),
    listeningServiceProvider.overrideWithValue(FakeListeningService()),
    screenPinProvider.overrideWithValue(screenPin),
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
        nickname: name, birthYear: DateTime.now().year - age, birthMonth: 1));
    await first?.call();
  });
  app.read(selectedChildIdProvider.notifier).state = child;
  final from = t.binding.clock.now();
  await t.pumpWidget(
      UncontrolledProviderScope(container: app, child: const BuraqApp()));
  await opens?.call();
  // يبدأ من الترحيب من لا حساب له، ومن رئيسية الطفل من له حساب، ومن أول التسجيل
  // من لم يكمله، ومن له أكثر من طفل يختار من يتعلّم.
  await until(t, () => find.byType(BootScreen).evaluate().isEmpty);
  opening = t.binding.clock.now().difference(from);
  app.read(routerProvider).go(path);
  await sees(t, shows);
  await settle(t);
  // ما وراء العلامة لا يُرسم حتى تأتي صوره، ولا تأتي هنا إلا لمن طلبها.
  if (!t.binding.sendFramesToEngine) await t.pump(FirstSight.patience);
  await t.pump();
  await t.pump();
}

/// ينظر إلى ما هو مفتوح الآن حتى آخره، واسمه في التقرير [at].
typedef Look = Future<void> Function(String at);

/// يلعب الطفل درس [id] كله، ويعود إلى الشاشة التي فتحه منها. و[hurried] لا ينتظر
/// نجومه: يرجع بعد آخر خطوة، والحفظ لم ينتهِ. و[seen] يُنادى عند كل ما يتغيّر أمام
/// الطفل: الخطوة، ثم خطؤه فيها، ثم حلّها، حتى النجوم. ويبدأ من الخطوة [from] إن
/// كان قد وصل إليها، ويقف عند [upTo] والدرس مفتوح.
Future<void> playLesson(WidgetTester t, String id,
    {bool hurried = false, Look? seen, int from = 0, int? upTo}) async {
  // على الهاتف الصغير قد يكون الزر تحت آخر الشاشة.
  Future<void> tap(String name) async {
    if (seen != null) {
      // حتى يهدأ ما تحرّك بعد اللمسة السابقة.
      await t.pump(const Duration(milliseconds: 500));
      await t.ensureVisible(key(name));
    }
    await t.pump();
    await t.tap(key(name));
  }

  work.again.clear();
  app.read(routerProvider).push('/lesson/$id');
  await settle(t);
  final lesson = (await t.runAsync(() => app.read(lessonProvider(id).future)))!;
  for (final (i, step) in lesson.steps.indexed.skip(from)) {
    if (i == upTo) return;
    final at = '$id، الخطوة ${i + 1} (${step.type.name})';
    // النجوم تظهر بعد الحفظ.
    if (step.type == StepType.reward && !hurried) {
      await sees(t, key('finish_button'));
      await settle(t);
    }
    await seen?.call(at);
    switch (step.type) {
      case StepType.listen:
        await tap('listen_button');
        // حتى يُسمع كله: درس بلا تسجيل ينتظر ثانيتين.
        await sees(t, key('next_button'));
      case StepType.repeat:
        while (key('next_button').evaluate().isEmpty) {
          await tap('repeat_button');
          await t.pump();
        }
      case StepType.choose:
        if (seen != null) {
          await tap('option_${(step.answer + 1) % step.options.length}');
          await settle(t);
          await seen('$at بعد خطأ');
        }
        await tap('option_${step.answer}');
      case StepType.surah:
        t.widget<SurahStepView>(find.byType(SurahStepView)).onDone();
      // الألعاب غير مخلوطة في الاختبارات (GameShuffle).
      case StepType.match:
        for (var i = 0; i < step.pairs.length; i++) {
          await tap('match_a_$i');
          await tap('match_b_$i');
        }
      case StepType.order:
        final pieces = step.items.isEmpty ? step.count : step.items.length;
        for (var i = 0; i < pieces; i++) {
          await tap('order_item_$i');
        }
      case StepType.memory:
        for (var i = 0; i < step.cards.length; i++) {
          await tap('memory_$i');
          await tap('memory_${i + step.cards.length}');
        }
      case StepType.trace:
        t.widget<TraceStepView>(find.byType(TraceStepView)).onSolved();
      case StepType.hadith || StepType.ayah || StepType.read:
        break;
      case StepType.reward:
        if (hurried) {
          // أُغلقت الشاشة قبل أن يردّ الحفظ.
          expect(key('finish_button'), findsNothing);
          await t.binding.handlePopRoute();
          await t.pump();
          await t.pump(const Duration(seconds: 1));
        } else {
          await tap('finish_button');
        }
        // حتى يصل ما حُفظ إلى الشاشات التي تحت الدرس.
        await until(t, () => work.again.contains(selectedChildProvider));
        await settle(t);
        return;
    }
    await settle(t);
    await seen?.call('$at بعد حلّها');
    await tap('next_button');
    hurried ? await t.pump() : await settle(t);
  }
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
