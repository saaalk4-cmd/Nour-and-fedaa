import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/email_line.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/core/widgets/whole_words.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/account_repository.dart';
import 'package:buraq/domain/pin_tries.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/lesson/choose_step.dart';
import 'package:buraq/features/onboarding/level_check_screen.dart';
import 'package:buraq/features/onboarding/onboarding_scaffold.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/every_screen.dart';
import 'helpers/whole_app.dart';

final _noon = DateTime(2026, 12, 6, 12);
final _pin = find.byType(PinEntry);

GoRouter get _router => app.read(routerProvider);

/// حساب ولي أمر، كلمة مروره «secret1» أو حساب جوجل.
class _Account extends Fake implements AccountRepository {
  _Account([this.method = SignInMethod.email]);
  final SignInMethod method;

  /// لا إنترنت، أو أُغلقت نافذة جوجل.
  String? problem;

  /// من وصلهم رابط تغيير كلمة المرور.
  final sentTo = <String>[];

  @override
  bool get isReal => true;

  @override
  Future<ParentAccount?> current() async =>
      ParentAccount(method: method, email: 'parent@example.com', uid: 'u1');

  @override
  Future<ParentAccount> signInWithEmail(String email, String password) async {
    if (email != 'parent@example.com' || password != 'secret1') {
      throw AccountException(authErrorMessage('wrong-password'));
    }
    return (await current())!;
  }

  @override
  Future<void> confirmIdentity(String password) async {
    if (problem case final p?) throw AccountException(p);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (problem case final p?) throw AccountException(p);
    sentTo.add(email);
  }
}

Future<void> _open(WidgetTester t, String path) async {
  _router.push(path);
  await settle(t);
}

Future<void> _type(WidgetTester t, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(find.byKey(ValueKey('key_$d')));
    await t.pump();
  }
  await settle(t);
}

/// يترك الهاتف، ثم يفتح التطبيقَ من يجده.
Future<void> _leaveAndReturn(WidgetTester t) async {
  await comeBack(t, _noon);
  await settle(t);
}

/// «لوحة ولي الأمر» وما يُفتح منها للأهل وحدهم: لا يصل إليها الطفل بلا الرمز، ولو
/// تركوها مفتوحة أو أعطوه الهاتف منها.
void main() {
  useWholeApp();

  Future<void> openHome(WidgetTester t, {int age = 9}) =>
      openApp(t, age, _noon, shows: find.byType(HomeScreen));

  group('a phone left on a parent page', () {
    testWidgets('asks for the PIN, on every one of them', (t) async {
      await openHome(t);
      for (final path in [
        ...screensForAll(child).where((p) => p.startsWith('/parent/')),
        '/story/s_kaaba', // مسودة يعاينها المراجع
      ]) {
        await goTo(t, '/home');
        if (path.startsWith('/story/')) await _open(t, '/parent/stories');
        await _open(t, path);
        expect(_pin, path == '/parent/pin' ? findsOneWidget : findsNothing,
            reason: path);

        await _leaveAndReturn(t);
        expect(find.text('أدخل رمز ولي الأمر'), findsOneWidget, reason: path);
        await t.binding.handlePopRoute();
        await settle(t);
        expect(find.byType(HomeScreen), findsOneWidget, reason: path);
        expect(_router.canPop(), isFalse, reason: path);
      }
      await closeApp(t);
    });

    testWidgets('gives the parent their place back', (t) async {
      await openHome(t, age: 13);
      await t.runAsync(
          () => changeQuestions(app, child, (b) => b.ask('ما الصيام؟', _noon)));
      await _open(t, '/parent/dashboard');
      await _open(t, '/parent/questions/$child');
      await t.enterText(key('reply_text_0'), 'أحسنت السؤال');

      await _leaveAndReturn(t);
      await _type(t, '9999');
      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      await _type(t, '1234');
      expect(_pin, findsNothing);
      expect(find.text('أحسنت السؤال'), findsOneWidget);
      _router.pop();
      await settle(t);
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('asks once, however often it is left', (t) async {
      await openHome(t);
      await _open(t, '/parent/dashboard');
      await _leaveAndReturn(t);
      await _leaveAndReturn(t);
      await _type(t, '1234');
      expect(_pin, findsNothing);
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('takes an open question with it', (t) async {
      await openHome(t);
      await _open(t, '/parent/dashboard');
      await t.tap(key('delete_$child'));
      await settle(t);
      await _leaveAndReturn(t);
      await t.tap(find.byType(BackButton));
      await settle(t);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(key('confirm_delete'), findsNothing);
      await closeApp(t);
    });
  });

  testWidgets('a child who tries numbers waits, wherever the PIN is asked for',
      (t) async {
    var at = _noon;
    PinTries.now = () => at;
    addTearDown(() => PinTries.now = DateTime.now);
    final wait = find.textContaining('ثم حاول');
    await openHome(t);
    await _open(t, '/parent');
    for (final pin in ['0000', '1111', '2222', '2018', '4321']) {
      expect(wait, findsNothing);
      await _type(t, pin);
    }
    expect(wait, findsOneWidget);
    await _type(t, '1234');
    expect(find.byType(ParentDashboardScreen), findsNothing);

    // ولا ينفعه أن يخرج ويعود، ولا أن يجرّب من باب آخر.
    await goTo(t, '/hifz');
    await t.tap(key('hifz_112'));
    await settle(t);
    await t.tap(key('sheet_seal'));
    await settle(t);
    expect(find.text('انتظر 1:00 ثم حاول'), findsOneWidget);
    await goTo(t, '/parent/pin');
    expect(wait, findsOneWidget);
    await goTo(t, '/parent');
    expect(wait, findsOneWidget);

    at = at.add(const Duration(minutes: 1));
    await until(t, () => wait.evaluate().isEmpty);
    await _type(t, '1234');
    expect(find.byType(ParentDashboardScreen), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('a child is not asked on their own pages', (t) async {
    await openHome(t);
    for (final path in ['/home', '/course', '/story/s_nuh', '/ask']) {
      await goTo(t, path);
      await _leaveAndReturn(t);
      expect(_pin, findsNothing, reason: path);
      expect(_router.state.uri.path, path);
    }
    // ولا مرتين عند باب الأهل.
    await goTo(t, '/home');
    await _open(t, '/parent');
    await _leaveAndReturn(t);
    await _type(t, '1234');
    expect(_pin, findsNothing);
    expect(find.byType(ParentDashboardScreen), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('a window over the app is not leaving it', (t) async {
    await openHome(t);
    await _open(t, '/parent/dashboard');
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(t);
    expect(_pin, findsNothing);
    await closeApp(t);
  });

  group('a parent who forgot the PIN', () {
    Future<void> forget(WidgetTester t, _Account account) async {
      await openApp(t, 9, _noon,
          shows: find.byType(HomeScreen),
          also: [accountRepositoryProvider.overrideWithValue(account)]);
      await _open(t, '/parent');
      await t.tap(key('forgot_pin'));
      await settle(t);
    }

    Future<void> confirm(WidgetTester t, String password) async {
      await t.enterText(key('account_password'), password);
      await t.pump();
      await t.tap(key('confirm_account'));
      await settle(t);
    }

    final fresh = find.text('اختر رمزًا جديدًا');

    testWidgets('chooses another with the password of the account', (t) async {
      await forget(t, _Account());
      expect(
          find.byWidgetPredicate(
              (w) => w is EmailLine && w.email == 'parent@example.com'),
          findsOneWidget);
      expect(t.widget<GoldButton>(key('confirm_account')).onPressed, isNull);
      await confirm(t, 'wrong12');
      expect(find.text('البريد أو كلمة المرور غير صحيحة'), findsOneWidget);
      expect(fresh, findsNothing);

      await confirm(t, 'secret1');
      expect(fresh, findsOneWidget);
      await _type(t, '5678');
      await _type(t, '5678');
      expect(find.text('تم تغيير الرمز'), findsOneWidget);

      // عند الباب، ولا يفتحه إلا الجديد.
      await _type(t, '1234');
      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      await _type(t, '5678');
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
      // ومن يغيّره من لوحته يُسأل عن الحالي.
      await _open(t, '/parent/pin');
      expect(find.text('أدخل الرمز الحالي'), findsOneWidget);
      _router
        ..pop()
        ..pop();
      await settle(t);
      expect(find.byType(HomeScreen), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('or with the Google account', (t) async {
      final account = _Account(SignInMethod.google)
        ..problem = 'لم يتم اختيار حساب جوجل';
      await forget(t, account);
      expect(key('account_password'), findsNothing);
      await t.tap(key('confirm_account'));
      await settle(t);
      expect(find.text('لم يتم اختيار حساب جوجل'), findsOneWidget);
      expect(fresh, findsNothing);

      account.problem = null;
      await t.tap(key('confirm_account'));
      await settle(t);
      expect(fresh, findsOneWidget);
      await closeApp(t);
    });

    testWidgets('and gets a link when the password is forgotten too',
        (t) async {
      final account = _Account()..problem = 'لا يوجد اتصال بالإنترنت';
      await forget(t, account);
      await t.tap(key('forgot_password'));
      await settle(t);
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);

      account.problem = null;
      await t.tap(key('forgot_password'));
      await settle(t);
      expect(account.sentTo, ['parent@example.com']);
      expect(
          find.text('أرسلنا رابط تغيير كلمة المرور إلى بريدك'), findsOneWidget);
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsNothing);
      await closeApp(t);
    });

    testWidgets('may go to read that mail, but not leave the new PIN open',
        (t) async {
      await openApp(t, 9, _noon,
          shows: find.byType(HomeScreen),
          also: [accountRepositoryProvider.overrideWithValue(_Account())]);
      await _open(t, '/parent/dashboard');
      await _leaveAndReturn(t);
      await t.tap(key('forgot_pin'));
      await settle(t);

      await _leaveAndReturn(t);
      expect(_pin, findsNothing);
      await confirm(t, 'secret1');
      expect(fresh, findsOneWidget);

      // الهاتف الآن بيد الطفل.
      await _leaveAndReturn(t);
      expect(fresh, findsNothing);
      await _type(t, '5678');
      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_router.canPop(), isFalse);
      await closeApp(t);
    });

    testWidgets('is not sent to an account that cannot be checked', (t) async {
      await openHome(t); // حساب محلي: يقبل أي كلمة مرور.
      await _open(t, '/parent');
      expect(_pin, findsOneWidget);
      expect(key('forgot_pin'), findsNothing);
      await closeApp(t);
    });
  });

  group('the level test, taken again from the report', () {
    Future<void> handOver(WidgetTester t) async {
      await openHome(t, age: 6);
      await _open(t, '/parent/dashboard');
      await _open(t, '/parent/report/$child');
      await t.ensureVisible(key('retake_check'));
      await t.tap(key('retake_check'));
      await settle(t);
      expect(find.byType(LevelCheckScreen), findsOneWidget);
    }

    void childAtHome() {
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ChildReportScreen, skipOffstage: false), findsNothing);
      expect(_router.canPop(), isFalse);
    }

    testWidgets('ends at the home of the child, with what comes next',
        (t) async {
      await handOver(t);
      await t.tap(key('surahs_next'));
      await settle(t);
      while (find.byType(ChooseStepView).evaluate().isNotEmpty) {
        final asked = t.widget<ChooseStepView>(find.byType(ChooseStepView));
        await t.tap(key('option_${asked.step.answer}'));
        await settle(t);
      }
      childAtHome();
      final now = t.widget<WholeWords>(key('continue_title')).text;
      // كما تظهر لمن يفتحها من جديد.
      await goTo(t, '/who');
      await goTo(t, '/home');
      expect(t.widget<WholeWords>(key('continue_title')).text, now);
      await closeApp(t);
    });

    testWidgets('left halfway, goes there too', (t) async {
      await handOver(t);
      await t.tap(key('leave_check'));
      await settle(t);
      childAtHome();
      await closeApp(t);
    });
  });
}
