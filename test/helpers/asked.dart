/// ما يُسأل عنه الأهل وما يُجابون به، ولا يراه من مضى كل شيء معه كما يريد: كلمة
/// مرور خاطئة، ورمز نُسي، وعمر لا يناسبه التطبيق، وبلاغ وصل، وطفل كبر. ومعه ما
/// يُقال للطفل في أول رمضان وآخره، وحين لا يصل صوت القارئ.
library;

import 'package:buraq/core/widgets/friendly_error.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/notifications/reminder_scheduler.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_download.dart';
import 'package:buraq/data/repositories/account_repository.dart';
import 'package:buraq/data/repositories/content_pause_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/features/lesson/meanings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'whole_app.dart';

/// حساب حقيقي يقبل ما يُكتب فيه حتى يُقال له [refuses].
class _Account extends Fake implements AccountRepository {
  _Account([this.method = SignInMethod.email]);

  final SignInMethod method;
  String? refuses;

  Future<T> _answer<T>(T yes) async =>
      refuses == null ? yes : throw AccountException(refuses!);

  ParentAccount get _parent =>
      ParentAccount(method: method, email: 'parent@example.com', uid: 'u1');

  @override
  bool get isReal => true;
  @override
  bool get supportsGoogle => true;
  @override
  Future<ParentAccount?> current() async => _parent;
  @override
  Future<ParentAccount> signUpWithEmail(String email, String password) =>
      _answer(_parent);
  @override
  Future<ParentAccount> signInWithEmail(String email, String password) =>
      _answer(_parent);
  @override
  Future<ParentAccount> signInWithGoogle() => _answer(_parent);
  @override
  Future<void> sendPasswordReset(String email) => _answer(null);
  @override
  Future<void> confirmIdentity(String password) => _answer(null);
}

List<Override> hisAccount(
        [SignInMethod method = SignInMethod.email, CloudStore? cloud]) =>
    [
      accountRepositoryProvider.overrideWithValue(_Account(method)),
      cloudStoreProvider.overrideWithValue(cloud ?? MemoryCloudStore()),
    ];

/// يجيب الحساب بعدها بـ[code] من أخطاء Firebase، أو يقبل إن كان فارغًا.
void refuses(String code) =>
    (app.read(accountRepositoryProvider) as _Account).refuses =
        code.isEmpty ? null : authErrorMessage(code);

/// يصل إلى [what]، ولو خرج من الشاشة إلى أعلى أو أسفل.
Future<void> _see(WidgetTester t, Finder what) async {
  if (what.evaluate().isEmpty) {
    final page = find.byType(Scrollable).first;
    t.state<ScrollableState>(page).position.jumpTo(0);
    await t.scrollUntilVisible(what, 100, scrollable: page);
  }
  await t.ensureVisible(what.first);
  await t.pump();
}

Future<void> _tap(WidgetTester t, Finder what) async {
  await _see(t, what);
  await t.tap(what.first);
  await settle(t);
}

Future<void> _press(WidgetTester t, String name) => _tap(t, key(name));

Future<void> _pin(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await _press(t, 'key_$d');
  }
}

/// صفحة الحساب: بريد ناقص، وكلمة مرور قصيرة، وحساب مسجّل بغير ما اختاره.
Future<void> signedUp(WidgetTester t, Look look) async {
  await goTo(t, '/onboarding/account');
  await look('الحساب');
  Future<void> writes(String email, String password) async {
    await t.enterText(key('email_field'), email);
    await t.enterText(key('password_field'), password);
  }

  Future<void> says(String words) async {
    await _see(t, find.text(words));
    await look('الحساب: $words');
  }

  await writes('parent', '123456');
  await _tap(t, find.text('إنشاء الحساب'));
  await says('البريد الإلكتروني غير صحيح');
  await writes('parent@example.com', '123');
  await _tap(t, find.text('إنشاء الحساب'));
  await says('كلمة المرور 6 أحرف على الأقل');

  refuses('account-exists-with-different-credential');
  await _press(t, 'google_sign_in');
  await says('هذا البريد مسجّل بكلمة مرور، ادخل بالبريد وكلمة المرور');

  await _tap(t, find.text('لدي حساب'));
  await writes('', '');
  await _tap(t, find.text('نسيت كلمة المرور'));
  await says('اكتب بريدك أولًا ثم اضغط «نسيت كلمة المرور»');
  refuses('');
  await writes('parent@example.com', '');
  await _tap(t, find.text('نسيت كلمة المرور'));
  await says('أرسلنا رابط تغيير كلمة المرور إلى بريدك');
}

/// رمز جديد أول مرة، ثم تغييره: أُعيد خطأً، وكُتب الحالي خطأً، ثم تغيّر.
Future<void> pinChosen(WidgetTester t, Look look) async {
  await goTo(t, '/onboarding/pin');
  await look('رمز جديد');
  await _pin(t, '2580');
  expect(find.text('أعد إدخال الرمز'), findsOneWidget);
  await look('رمز جديد: يعيده');
  await _pin(t, '2581');
  expect(find.textContaining('غير متطابقين'), findsOneWidget);
  await look('رمز جديد: لم يتطابقا');

  await goTo(t, '/parent/pin');
  await look('تغيير الرمز');
  await _pin(t, '4321');
  expect(find.text('الرمز الحالي غير صحيح'), findsOneWidget);
  await look('تغيير الرمز: الحالي خطأ');
  await _pin(t, '1234');
  expect(find.text('اختر رمزًا جديدًا'), findsOneWidget);
  await look('تغيير الرمز: الجديد');
  await _pin(t, '2580');
  expect(find.text('أعد إدخال الرمز الجديد'), findsOneWidget);
  await look('تغيير الرمز: يعيده');
  await _pin(t, '2581');
  expect(find.textContaining('غير متطابقين'), findsOneWidget);
  await look('تغيير الرمز: لم يتطابقا');
  await _pin(t, '2580');
  await _pin(t, '2580');
  expect(find.text('تم تغيير الرمز'), findsOneWidget);
  await look('تغيّر الرمز');
}

/// من نسي رمزه: كلمة مرور خاطئة، ثم رابط لتغييرها.
Future<void> pinForgotten(WidgetTester t, Look look) async {
  await goTo(t, '/forgot-pin');
  await look('نسيت الرمز');
  await t.enterText(key('account_password'), 'secret1');
  await t.pump();
  refuses('wrong-password');
  await _press(t, 'confirm_account');
  expect(find.text('البريد أو كلمة المرور غير صحيحة'), findsOneWidget);
  await look('نسيت الرمز: كلمة مرور خاطئة');
  refuses('');
  await _press(t, 'forgot_password');
  expect(find.textContaining('أرسلنا رابط'), findsOneWidget);
  await look('نسيت الرمز: وصله الرابط');
  await _press(t, 'confirm_account');
  expect(find.text('اختر رمزًا جديدًا'), findsOneWidget);
  await look('نسيت الرمز: يختار غيره');
}

/// من نسي رمزه وحسابه بجوجل: اختار حسابًا غيره. ثم أراد أن يحذف حسابه.
Future<void> withGoogle(WidgetTester t, Look look) async {
  await goTo(t, '/forgot-pin');
  expect(find.text('أكّد بحساب جوجل'), findsOneWidget);
  refuses('user-mismatch');
  await _press(t, 'confirm_account');
  expect(find.textContaining('اختر حساب جوجل نفسه'), findsOneWidget);
  await look('نسيت الرمز: حساب جوجل آخر');

  await goTo(t, '/parent/about');
  await _press(t, 'delete_account');
  expect(find.textContaining('اختيار حساب جوجل للتأكيد'), findsOneWidget);
  await look('حذف حساب جوجل');
  await _press(t, 'confirm_delete_account');
  await sees(t, find.textContaining('اختر حساب جوجل نفسه'));
  await look('حذف حساب جوجل: حساب آخر');
}

/// أراد أن يكمل ولم يكتب لقبًا، ثم ولم يختر ميلاده. ثم عمر لا يناسبه التطبيق: أصغر من
/// سنتين، أو أكبر من 14.
Future<void> wrongAge(WidgetTester t, Look look) async {
  await goTo(t, '/onboarding/child');
  for (final (name, says) in [
    ('', 'اكتب لقبًا لطفلك أولًا'),
    ('نجمة', 'اختر شهر الميلاد وسنته'),
  ]) {
    app.read(childDraftProvider.notifier).state = ChildDraft(nickname: name);
    await settle(t);
    await _tap(t, find.text('التالي'));
    await _see(t, find.text(says));
    await look(says);
  }
  for (final (age, says) in [
    (0, 'براق مناسب من سنتين فما فوق'),
    (17, 'براق مخصص حتى 14 سنة'),
  ]) {
    app.read(childDraftProvider.notifier).state =
        app.read(childDraftProvider).copyWith(
              nickname: 'نجمة',
              birthYear: DateTime.now().year - age,
              birthMonth: 1,
            );
    await settle(t);
    await _see(t, find.textContaining(says));
    await look('طفل عمره $age');
  }
  await _tap(t, find.byKey(const ValueKey('birth_month')));
  await look('قائمة الشهور');
  // تُغلق إن تغيّر حجم الخط وهي مفتوحة.
  final august = find.text('أغسطس');
  if (august.evaluate().isEmpty) {
    await _tap(t, find.byKey(const ValueKey('birth_month')));
  }
  await t.tap(august.last);
  await settle(t);
  await _tap(t, find.byKey(const ValueKey('birth_year')));
  await look('قائمة السنين');
}

/// المستوى: البراعم بلا اختبار، ومن يُسأل قد لا يعرف.
Future<void> levelAsked(WidgetTester t, Look look) async {
  await goTo(t, '/onboarding/level');
  await look('قبل اختبار المستوى');
  await goTo(t, '/onboarding/check');
  if (key('surahs_next').evaluate().isEmpty) {
    expect(find.text('سنبدأ من البداية'), findsOneWidget);
    await look('بلا اختبار');
    return;
  }
  await _press(t, 'surahs_next');
  for (var question = 1; key('skip_question').evaluate().isNotEmpty;) {
    await _see(t, key('skip_question'));
    await look('سؤال ${question++} من اختبار المستوى');
    await _press(t, 'skip_question');
  }
}

/// طفل أتمّ هذا الشهر 8 سنوات ولم يكمل منهجه، وقسم أوقفه فريق براق، وهاتف يمنع التذكير.
Future<void> outgrewIt() async {
  await app
      .read(settingsRepositoryProvider)
      .write(ContentPauseRepository.key, '{"sections_off":["quran"]}');
  final sessions =
      await app.read(sessionRepositoryProvider).forLevel(CourseLevel.atfal2);
  for (final lesson in sessions.take(34).expand((s) => s.lessons)) {
    await app
        .read(progressRepositoryProvider)
        .complete(childId: child, lessonId: lesson, stars: 3);
  }
  final db = await AppDatabase.instance.database;
  await db.update(
      'children',
      {
        'birth_month': DateTime.now().month,
        'course_level': CourseLevel.atfal2.key,
      },
      where: 'id = ?',
      whereArgs: [child]);
}

class _NoReminders extends NoopReminderScheduler {
  @override
  Future<bool> requestPermission() async => false;
}

List<Override> noReminders() =>
    [reminderSchedulerProvider.overrideWithValue(_NoReminders())];

Future<void> seldomInTheDashboard(WidgetTester t, Look look) async {
  await goTo(t, '/parent/dashboard');
  await _see(t, key('outgrown_$child'));
  await look('كبر عن منهج لم يكمله');
  await _see(t, find.textContaining('موقوف مؤقتًا'));
  await look('قسم أوقفه فريق براق');
  await _press(t, 'reminder_daily');
  expect(find.textContaining('اسمح لبراق بالإشعارات'), findsOneWidget);
  await look('الهاتف يمنع التذكير');
}

/// حساب الأسرة على الهاتف، ولا إنترنت يصل به إلى ملفات أطفالها.
class _FarCloud extends MemoryCloudStore {
  @override
  Future<List<Map<String, dynamic>>> loadChildren(String uid) async =>
      throw Exception('unavailable');
}

List<Override> farFromTheFamily() => [
      ...hisAccount(SignInMethod.email, _FarCloud()),
      firebaseReadyProvider.overrideWithValue(true),
    ];

/// يحذف طفلًا له حساب، ثم يدخل حسابه ولا طفل على الهاتف.
Future<void> familyNotHere(WidgetTester t, Look look) async {
  await goTo(t, '/parent/dashboard');
  await _press(t, 'delete_$child');
  await look('حذف طفل من حساب الأسرة');
  await _press(t, 'confirm_delete');

  await goTo(t, '/onboarding/account');
  await _tap(t, find.text('لدي حساب'));
  await t.enterText(key('email_field'), 'parent@example.com');
  await t.enterText(key('password_field'), '123456');
  await _tap(t, find.text('الدخول'));
  expect(key('go_on_without'), findsOneWidget);
  await look('لم تصل ملفات الأطفال');
}

/// التلاوة بلا إنترنت: تُحمّل، ثم انقطعت، ثم امتلأ الهاتف، ثم اكتملت.
class _Download extends QuranDownload {
  @override
  QuranDownloadState build() => QuranDownloadState(surahs: _surahs);

  static final _surahs = [for (var n = 77; n <= 114; n++) n];

  @override
  Future<void> count() async {}

  void reaches(int saved,
          {String? now, bool failed = false, bool full = false}) =>
      state = QuranDownloadState(
        surahs: _surahs,
        saved: _surahs.take(saved).toSet(),
        now: now,
        failed: failed,
        full: full,
      );
}

List<Override> itsDownload() =>
    [quranDownloadProvider.overrideWith(_Download.new)];

Future<void> recitationsSaved(WidgetTester t, Look look) async {
  await goTo(t, '/parent/about');
  await _see(t, key('offline_quran_tile'));
  final download = app.read(quranDownloadProvider.notifier) as _Download;
  for (final (name, show) in <(String, VoidCallback)>[
    ('لم تبدأ', () => download.reaches(0)),
    ('تُحمّل الآن', () => download.reaches(12, now: 'المطففين')),
    ('بعضها', () => download.reaches(12)),
    ('انقطع الإنترنت', () => download.reaches(12, failed: true)),
    ('امتلأ الهاتف', () => download.reaches(12, failed: true, full: true)),
    ('كلها', () => download.reaches(38)),
  ]) {
    show();
    await settle(t);
    await _see(t, key('offline_quran_tile'));
    await look('تلاوات الهاتف: $name');
  }
}

Future<void> aLesson() => app
    .read(progressRepositoryProvider)
    .complete(childId: child, lessonId: 'a2_ar_05', stars: 3);

/// تقرير الطفل: بلاغ وصل، ومشاركة تعذّرت، وأسئلة لم تُكتب بعد، ومصدر لا يوجد.
Future<void> reported(WidgetTester t, Look look) async {
  await goTo(t, '/parent/report/$child');
  await _press(t, 'report_problem_0');
  await _press(t, 'report_kind_text');
  await look('بلاغ عن درس');
  await _press(t, 'report_send');
  await sees(t, find.textContaining('وصل البلاغ'));
  await look('وصل البلاغ');
  // الخبر يغطي الزر حتى يذهب.
  await until(t, () => find.byType(SnackBar).evaluate().isEmpty);
  await _press(t, 'trial_summary_share');
  await sees(t, find.textContaining('تعذّرت المشاركة'));
  await look('تعذّرت المشاركة');

  await goTo(t, '/parent/questions/$child');
  expect(key('questions_empty'), findsOneWidget);
  await look('لا أسئلة');

  await goTo(t, '/parent/sources');
  await t.enterText(key('sources_search'), 'ظظظ');
  await settle(t);
  expect(find.textContaining('لا نتائج'), findsOneWidget);
  await look('لا مصدر بهذا الاسم');
}

/// رمضان في أوله وآخره: بعد غد، ثم غدًا، ثم انتهى.
Future<void> aroundRamadan(WidgetTester t, Look look) async {
  for (final (day, says) in [
    (DateTime(2027, 2, 6, 12), 'بقي يومان على رمضان'),
    (DateTime(2027, 2, 7, 12), 'رمضان غدًا'),
    (DateTime(2027, 3, 10, 12), 'انتهى رمضان هذا العام'),
  ]) {
    setClocks(day);
    await goTo(t, '/ramadan');
    expect(find.textContaining(says), findsOneWidget, reason: says);
    await look('رمضان: $says');
    if (day.month == 2) {
      await goTo(t, '/home');
      await _see(t, key('open_ramadan'));
      await look('الرئيسية: $says');
    }
  }
}

/// ما في الدروس ولا يأتي إلا في بعضها: ترديد كل آية، ومعنى آيات يشرحها التفسير معًا.
Future<void> inSomeLessons(WidgetTester t, Look look) async {
  await goTo(t, '/lesson/ay_s032_q');
  expect(find.textContaining('نردّد خلف الشيخ'), findsOneWidget);
  await look('درس يردّد كل آية');
  Navigator.of(t.element(find.byType(Scaffold).first)).push(
      MaterialPageRoute<void>(
          builder: (_) => Scaffold(
                  body: ListView(
                      padding: const EdgeInsets.all(20),
                      children: const [
                    TafsirMeaningCard(surah: 103, ayah: 2),
                    TafsirMeaningCard(surah: 102, ayah: 8),
                  ]))));
  await settle(t);
  expect(find.byKey(const Key('tafsir_meaning')), findsNWidgets(2));
  await look('معنى آيات معًا');
}

/// ما يُقال لأي أحد: لم يصل صوت القارئ، وشاشة لم تُرسم.
Future<void> saidToAnyone(WidgetTester t, Look look) async {
  await goTo(t, '/achievements');
  app.read(recitationFailedProvider.notifier).state++;
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  expect(find.byType(SnackBar), findsOneWidget);
  await look('لم يصل صوت القارئ');

  final context = t.element(find.byType(Scaffold).first);
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: FriendlyError())));
  await settle(t);
  await look('شاشة لم تُرسم');
}
