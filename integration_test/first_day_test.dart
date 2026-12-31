import 'dart:async';
import 'dart:io';

import 'package:buraq/app.dart';
import 'package:buraq/core/feedback/sfx.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/features/lesson/ayah_text.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

import '../test/helpers/every_screen.dart';

/// ينتظر في الوقت الحقيقي والشاشة تتحرك.
Future<void> wait(WidgetTester t, int ms) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// يطلب من `tool/ci/phone_hands.py` ما لا يستطيعه التطبيق: لقطة للشاشة كلها،
/// أو قطع الإنترنت، أو زر الرئيسية… وينتظر حتى يتم، ويعيد ما قاله.
Future<String> outside(String what, {int seconds = 70}) async {
  final res = await http
      .get(Uri.parse('http://127.0.0.1:8765/$what'))
      .timeout(Duration(seconds: seconds));
  debugPrint('BURAQ $what: ${res.body}');
  expect(res.statusCode, 200, reason: '$what: ${res.body}');
  return res.body;
}

Future<void> shot(WidgetTester t, String name) async {
  await wait(t, 1200);
  // ما يراه التطبيق من أزرار الهاتف فوق أسفله.
  final foot = t.view.viewPadding.bottom / t.view.devicePixelRatio;
  await outside('shot/$name/${foot.round()}');
}

/// كل كلام على الشاشة الآن، ليُعرف من السجل أين توقفت الرحلة.
String onScreen() => find
    .byType(Text, skipOffstage: true)
    .evaluate()
    .map((e) => (e.widget as Text).data ?? '')
    .where((s) => s.trim().isNotEmpty)
    .take(40)
    .join(' | ');

Future<void> until(
    WidgetTester t, String what, FutureOr<bool> Function() happened,
    {int seconds = 40}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!await happened()) {
    if (DateTime.now().isAfter(end)) {
      debugPrint('BURAQ stuck on: ${onScreen()}');
      await shot(t, 'stuck');
      fail('لم يحدث خلال $seconds ثانية: $what');
    }
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> seen(WidgetTester t, Finder f, {int seconds = 40}) =>
    until(t, f.describeMatch(Plurality.one), () => f.evaluate().isNotEmpty,
        seconds: seconds);

/// ينزل حتى يظهر: ما تحت طرف الشاشة لم تبنه القائمة بعد.
Future<void> reach(WidgetTester t, Finder f) async {
  await seen(t, find.byType(Scrollable));
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
}

Future<void> tap(WidgetTester t, Finder f) async {
  debugPrint('BURAQ tap ${f.describeMatch(Plurality.one)}');
  await seen(t, f);
  await wait(t, 500); // تنتهي حركة الدخول
  await t.ensureVisible(f.first);
  await wait(t, 300);
  await t.tap(f.first);
  await wait(t, 500);
}

/// يكتب في السجل كم انتظر الطفل بعد [open] حتى ظهر [what]: بطاقات الصفحة تنتظر
/// آخرها، وتظهر كلها معًا.
Future<void> timed(WidgetTester t, String page, Finder what,
    FutureOr<void> Function() open) async {
  final since = Stopwatch()..start();
  await open();
  while (what.evaluate().isEmpty && since.elapsed.inSeconds < 20) {
    await t.pump(const Duration(milliseconds: 10));
  }
  debugPrint('BURAQ $page came whole in ${since.elapsedMilliseconds} ms');
  await seen(t, what);
}

/// حتى يُفتح كيبورد الهاتف نفسه لمن يكتب في [field]، وما يكتبه كله فوقه.
Future<void> writesIn(WidgetTester t, Finder field) async {
  final words = find.descendant(of: field, matching: find.byType(EditableText));
  final view = t.view;
  double keyboard() => view.viewInsets.bottom / view.devicePixelRatio;
  final screen = view.physicalSize.height / view.devicePixelRatio;
  try {
    await until(
        t,
        'يكتب في ${field.describeMatch(Plurality.one)} فوق الكيبورد',
        () =>
            t.widget<EditableText>(words).focusNode.hasFocus &&
            keyboard() > 100 &&
            t.getRect(words).bottom <= screen - keyboard());
  } finally {
    debugPrint('BURAQ typing: the keyboard takes ${keyboard().round()} of '
        '${screen.round()}, the words end at ${t.getRect(words).bottom.round()}');
  }
}

Future<void> typePin(WidgetTester t) async {
  await seen(t, find.byType(PinEntry));
  for (final d in ['1', '2', '3', '4']) {
    await tap(
        t, find.descendant(of: find.byType(PinEntry), matching: find.text(d)));
  }
}

Future<bool> online() async {
  try {
    final s = await Socket.connect('cdn.islamic.network', 443,
        timeout: const Duration(seconds: 3));
    s.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

/// رحلة أسرة جديدة على هاتف أندرويد بالإضافات الحقيقية كلها: قاعدة البيانات
/// والملفات والصوت والميكروفون والإنترنت والإشعارات. يشغّلها
/// `tool/ci/phone.sh walk`، من نسخة نهائية (release) كالتي تُحمَّل.
///
/// الحساب محلي على الهاتف، فلا يُنشأ شيء في Firebase.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  tearDownAll(() => outside('finished/'
      '${binding.failureMethodsDetails.isEmpty ? 'passed' : 'failed'}'));

  testWidgets('a new family signs up, and the child memorises without internet',
      (t) async {
    await outside('opened');
    await t.pumpWidget(ProviderScope(
      overrides: [
        childDraftProvider.overrideWith((_) => ChildDraft(
            nickname: 'نجمة',
            birthYear: DateTime.now().year - 6,
            birthMonth: 1)),
      ],
      child: const BuraqApp(),
    ));
    final app = ProviderScope.containerOf(t.element(find.byType(BuraqApp)));
    final router = app.read(routerProvider);

    // التسجيل.
    await seen(t, find.text('ابدأ'));
    await shot(t, 'welcome');
    await tap(t, find.text('ابدأ'));
    final email = find.byKey(const Key('email_field'));
    final password = find.byKey(const Key('password_field'));
    await seen(t, email);
    await shot(t, 'account');
    // بكيبورد الهاتف نفسه: زره ينقله من البريد إلى كلمة المرور، ثم ينشئ الحساب.
    await outside('keyboard');
    await tap(t, email);
    await writesIn(t, email);
    await outside('type/parent@example.com');
    await writesIn(t, password);
    await shot(t, 'keyboard');
    await outside('type/123456');
    await seen(t, find.byType(PinEntry));
    expect(
        (await app.read(accountProvider.future))?.email, 'parent@example.com');
    await wait(t, 2000); // قد يعرض الهاتف أن يحفظ كلمة المرور
    await outside('front');
    await typePin(t);
    await typePin(t);
    await seen(t, find.text('التالي'));
    await shot(t, 'child');
    await tap(t, find.text('التالي'));
    await tap(t, find.text('تأكيد'));
    await tap(t, find.text('تخطَّ الآن'));
    final enter = find.text('ادخل إلى الرئيسية');
    await seen(t, enter);
    await wait(t, 500);
    await t.ensureVisible(enter);
    await wait(t, 300);
    await timed(
        t, 'the first home', find.text('حصة اليوم'), () => t.tap(enter));
    await shot(t, 'home');

    // صوت الدرس من داخل التطبيق: زر «التالي» يظهر بعد سماعه كله. وفي المساء
    // «ركن الاستماع» فوق الدرس، فيقع على هاتف صغير تحت طرف الشاشة.
    await reach(t, find.byKey(const Key('continue_title')));
    await tap(t, find.byKey(const Key('continue_title')));
    await seen(t, find.byKey(const Key('listen_button')));
    await shot(t, 'lesson');
    // تغيّرت خلفية الهاتف وألوانه والطفل في الدرس: يبقى في مكانه.
    await outside('look');
    await tap(t, find.byKey(const Key('listen_button')));
    await tap(t, find.byKey(const Key('next_button')));
    // خرج منه بزر الرجوع: حين يعود يكمل من الخطوة التي وصل إليها.
    await outside('back');
    await until(
        t, 'خرج من الدرس', () => find.byType(LessonScreen).evaluate().isEmpty);
    await tap(t, find.byKey(const Key('continue_title')));
    await seen(t, find.byKey(const Key('from_the_start')));
    await shot(t, 'halfway');

    // كل شاشة تُفتح بلا خطأ، ويُجمع ما فيها من أخطاء ليُرى كله مرة واحدة.
    final child = (await app.read(childrenProvider.future)).single.id;
    final problems = <String>[];
    void note(String where) {
      final e = t.takeException();
      if (e != null) problems.add('$where: $e');
    }

    note('sign_up');
    final album = {
      '/session/1': 'session',
      '/hifz': 'sky',
      '/section/quran': 'quran',
      '/course': 'map',
      '/garden': 'garden',
      '/coloring': 'coloring',
      '/stories': 'stories',
      '/story/s_nuh': 'story',
      '/listen': 'listen',
      '/achievements': 'achievements',
      '/parent': 'gate',
      '/parent/dashboard': 'dashboard',
      '/parent/about': 'corner',
      '/parent/sources': 'sources',
      '/parent/report/$child': 'report',
    };
    for (final path in [...screensForAge(6), ...screensForAll(child)]) {
      debugPrint('BURAQ open $path');
      router.go(path);
      await wait(t, 900);
      if (album[path] case final name?) await shot(t, name);
      note(path);
    }
    // حين يُبحث عن عطل نادر تُعاد الرحلة إلى هنا مرات، كل مرة من هاتف فارغ.
    if (await outside('tours') == 'only') return expect(problems, isEmpty);

    for (final (path, what) in [
      ('/home', find.text('حصة اليوم')),
      ('/section/quran', find.byKey(const Key('open_recite'))),
      ('/stories', find.byKey(const Key('story_icon_s_nuh'))),
      ('/parent/about', find.byKey(const Key('offline_quran_tile'))),
      ('/parent/dashboard', find.byKey(const Key('parents_corner_tile'))),
    ]) {
      router.go('/who');
      await wait(t, 900);
      await timed(t, path, what, () => router.go(path));
    }

    // آخر «قسم الوالدين»: إصدار النسخة، كما يقوله أندرويد نفسه.
    router.go('/parent/about');
    final version = find.byKey(const Key('app_version'));
    await reach(t, version);
    final says = t.widget<Text>(version).data!;
    debugPrint('BURAQ version: $says');
    expect(says, matches(r'^الإصدار \d+\.\d+\.\d+$'));
    note('version');

    // «اسمع وردّد»: سورة الإخلاص كلها، ثم الفانوس المنوّر. وفي وسطها ما يحدث في
    // كل بيت. تعيد كم ثانية استغرقت.
    final done = find.byKey(const Key('practice_done'));
    Future<int> hearIkhlas(String name,
        {int times = 1, required Future<void> Function() meanwhile}) async {
      router.go('/home');
      await wait(t, 800);
      unawaited(router.push('/hifz/112'));
      await tap(t, find.byKey(Key('practice_times_$times')));
      await seen(t, find.byKey(const Key('ayahs')));
      await tap(t, find.byKey(const Key('surah_play')));
      await until(t, 'سُمع القارئ',
          () => t.widget<AyahText>(find.byType(AyahText)).current != null);
      final since = Stopwatch()..start();
      await shot(t, name);
      await meanwhile();
      await wait(t, 500);
      expect(done, findsNothing, reason: 'انتهت السورة قبل أوانها');
      await seen(t, done, seconds: 120);
      note(name);
      return since.elapsed.inSeconds;
    }

    // لمس الطفل زرًا له صوت: يكمل القارئ معه.
    final length =
        await hearIkhlas('recitation', meanwhile: () => Sfx.play(SfxSound.tap));
    final ikhlas = await app.read(quranSourceProvider).surah(112);
    expect(await app.read(ayahAudioCacheProvider).hasAll(ikhlas.recitation),
        isTrue,
        reason: 'التلاوة لم تُحفظ على الهاتف');

    await outside('offline');
    await until(t, 'انقطع الإنترنت', () async => !await online());
    // خرج الأهل من التطبيق أطول من السورة: تنتظرهم، ولا تكمل وحدها.
    await hearIkhlas('recitation_offline',
        meanwhile: () => outside('away/${length + 5}'));
    final sky = await app.read(hifzRepositoryProvider).sky(child);
    expect(sky.bySurah(112)!.days, 1, reason: 'لم يُحسب يوم التدريب');

    // هاتف يطفئ شاشته بعد 15 ثانية، والطفل يسمع ويردّد ولا يلمسها.
    await outside('impatient');
    await hearIkhlas('repeating',
        times: 3, meanwhile: () => outside('awake/40'));

    // زر الرجوع في أندرويد يعود إلى الشاشة السابقة.
    await outside('back');
    await until(
        t, 'رجع إلى الرئيسية', () => find.byType(AyahText).evaluate().isEmpty);
    await seen(t, find.text('الرئيسية'));

    // «ركن الاستماع» بلا إنترنت: ينام الهاتف وتكمل القصص واحدة بعد أخرى، ومن
    // خرج منه سكت كله.
    router.go('/listen');
    await reach(t, find.byKey(const Key('listen_s_dove_ant')));
    await tap(t, find.byKey(const Key('listen_s_dove_ant')));
    Listening listening() => app.read(listeningProvider);
    await until(
        t,
        'سُمع الراوي',
        () =>
            listening().step == ListeningStep.playing &&
            !listening().waiting &&
            listening().heard > 0);
    await shot(t, 'listening');
    await outside('night/100', seconds: 220);
    debugPrint('BURAQ heard at night: ${listening().at} ${listening().step}');
    expect(listening().step, ListeningStep.playing);
    expect(listening().at, greaterThan(0),
        reason: 'لم تكمل القصص والهاتف نائم');
    await shot(t, 'listened');
    note('listen');
    router.go('/home');
    await outside('silent');

    // «سلّم الهاتف لطفلك»: يوافق ولي الأمر في نافذة أندرويد، فيبقى التطبيق وحده على
    // الشاشة. ما اختفى عنها ثم عاد يُطلب بعده الرمز.
    var hidden = false;
    final leaving = AppLifecycleListener(onHide: () => hidden = true);
    Future<void> handOver() async {
      router.go('/parent/dashboard');
      await tap(t, find.byKey(const Key('hand_over')));
      await outside('agree', seconds: 150);
      await seen(t, find.text('حصة اليوم'));
    }

    await handOver();
    hidden = false;
    await outside('held', seconds: 120);
    expect(hidden, isFalse, reason: 'خرج الطفل من التطبيق');
    note('held');

    // «سمّعني»: يسجّل الطفل تلاوته ويسمع نفسه. وأول مرة يسأله أندرويد عن الميكروفون،
    // والتطبيق وحده على الشاشة.
    unawaited(router.push('/recite/112'));
    final record = find.byKey(const Key('recite_record'));
    await tap(t, record);
    await outside('allow', seconds: 120);
    await seen(t, find.text('إيقاف'));
    await tap(t, record);
    await seen(t, find.text('كيف كانت تلاوتك؟'));
    note('first_recording');

    // يستعيد ولي الأمر هاتفه برمزه، ويخرج منه. ومن يفتح التطبيق بعده ولوحته مفتوحة
    // يُطلب منه الرمز. والهاتف المشغول قد لا يكون أخفى التطبيق بعد ثانيتين، فيُترك أطول.
    router.go('/home');
    await wait(t, 800);
    unawaited(router.push('/parent'));
    await typePin(t);
    await tap(t, find.byKey(const Key('take_back')));
    await seen(t, find.byKey(const Key('hand_over')));
    hidden = false;
    for (final seconds in [2, 10, 30]) {
      if (!hidden) await outside('away/$seconds');
    }
    expect(hidden, isTrue, reason: 'لم يختفِ التطبيق وقد تُرك نصف دقيقة');
    await typePin(t);
    await seen(t, find.byKey(const Key('hand_over')));
    note('taken_back');

    router.go('/home');
    await wait(t, 800);
    unawaited(router.push('/recite/112'));
    await tap(t, record);
    await seen(t, find.text('إيقاف'));
    await shot(t, 'recording');
    await tap(t, record);
    await seen(t, find.text('كيف كانت تلاوتك؟'));
    await tap(t, find.byKey(const Key('recite_playback')));
    await until(t, 'انتهى تسجيل الطفل',
        () => find.byIcon(Icons.graphic_eq).evaluate().isEmpty);
    await shot(t, 'recorded');
    note('recite');

    // هاتف تُرك مفتوحًا: تنطفئ شاشته وحدها، ويعود التطبيق معها كما كان.
    router.go('/home');
    await seen(t, find.text('الرئيسية'));
    await outside('asleep', seconds: 300);
    await wait(t, 1000);
    await tap(t, find.text('دروسي'));
    await shot(t, 'awake_again');
    note('awake_again');

    // وقت اليوم يُحسب، فالحد اليومي الذي يضعه الأهل يعمل على هذا الهاتف.
    expect(
        await app
            .read(usageRepositoryProvider)
            .secondsOn(child, DateTime.now()),
        greaterThan(60));

    // يختم ولي الأمر سورة حفظها طفله، ويرسل شهادتها صورةً إلى العائلة.
    router.go('/parent/hifz/$child');
    await tap(t, find.byKey(const Key('seal_1')));
    await tap(t, find.byKey(const Key('surah_certificate_1')));
    final share = find.byKey(const Key('share_certificate'));
    await seen(t, share);
    await shot(t, 'certificate');
    // بلا انتظار بعد اللمسة: نافذة المشاركة قد توقف رسم التطبيق.
    hidden = false;
    await t.tap(share);
    await outside('shared', seconds: 100);
    await wait(t, 1000);
    if (hidden) await typePin(t);
    leaving.dispose();
    await tap(t, find.text('إغلاق'));
    note('share');

    // نسخة Google الاحتياطية لا تأخذ من بيانات الطفل شيئًا.
    await outside('backup', seconds: 100);

    // تذكير ولي الأمر: يفعّله، فيصل في موعده. وساعة الهاتف تتقدّم إليه، فهو آخر
    // ما في الرحلة.
    await outside('notifications');
    router.go('/parent/dashboard');
    final daily = find.byKey(const Key('reminder_daily'));
    await reach(t, daily);
    await tap(t, daily);
    await seen(t, find.byKey(const Key('reminder_hour_17')));
    await outside('reminder/17', seconds: 200);
    note('reminder');

    // تجربة: مكالمة ترن والهاتف مع الطفل، ثم هاتف له رمز قفل.
    Future<void> learn(String what, String ring, String then) async {
      try {
        await handOver();
        if (ring.isNotEmpty) await outside(ring, seconds: 120);
        router.go('/parent/dashboard');
        await seen(t, find.byKey(const Key('take_back')));
        await wait(t, 800);
        await t.tap(find.byKey(const Key('take_back')));
        await outside(then, seconds: 150);
        await wait(t, 2000);
        debugPrint('BURAQ after $what: ${onScreen()}');
      } catch (e) {
        debugPrint('BURAQ $what fell: $e');
      }
      await outside('loose');
    }

    await learn('a call', 'rings', 'answered');
    await outside('lock');
    await learn('a lock', '', 'unlock');
    note('own_lock');
    expect(problems, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 22)));
}
