import 'dart:async';
import 'dart:io';

import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/account_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/onboarding/account_screen.dart';
import 'package:buraq/features/onboarding/welcome_screen.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

/// حساب يتأخر خادمه.
class _Account extends Fake implements AccountRepository {
  _Account({this.signedIn = true});

  bool signedIn;
  final answer = Completer<void>();
  static const _parent = ParentAccount(
      method: SignInMethod.email, email: 'parent@example.com', uid: 'u1');

  @override
  bool get isReal => true;

  @override
  bool get supportsGoogle => false;

  @override
  Future<ParentAccount?> current() async => signedIn ? _parent : null;

  @override
  Future<ParentAccount> signInWithEmail(String email, String password) async {
    await answer.future;
    signedIn = true;
    return _parent;
  }

  @override
  Future<void> confirmIdentity(String password) => answer.future;

  @override
  Future<void> deleteAccount() async => signedIn = false;
}

/// أقواس [src] من [at] (أولها) إلى آخرها، أو من آخرها رجوعًا إلى أولها.
String _between(String src, int at, String open, String close,
    {bool back = false}) {
  var depth = 0;
  for (var i = at; i >= 0 && i < src.length; back ? i-- : i++) {
    if (src[i] == open) depth++;
    if (src[i] == close) depth--;
    if (depth == 0) {
      return back ? src.substring(i, at + 1) : src.substring(at, i + 1);
    }
  }
  return '';
}

/// من طلب شيئًا ثم أغلق الشاشة قبل أن ينتهي: يتمّ كله، ولا يُنسى آخره.
void main() {
  useWholeApp();

  test('no screen counts on being open after a wait', () {
    // `ref` الشاشة المغلقة يرمي خطأ، فيضيع كل ما بعده. ومن أراد أن يُكمل بعدها
    // أخذ `ref.app` قبل الانتظار، ومن لا يهمّه إلا الشاشة سأل `mounted`.
    final late = <String>[];
    final screens = [
      for (final dir in ['lib/features', 'lib/core'])
        ...Directory(dir).listSync(recursive: true).whereType<File>()
    ];
    for (final f in screens) {
      final src = f.readAsStringSync();
      for (final fn in RegExp(r'\)\s*async\s*\{').allMatches(src)) {
        // بيانات الشاشات (screenData ونحوها) لها `ref` غير هذا.
        final takes = _between(src, fn.start, '(', ')', back: true);
        if (RegExp(r'^\(ref\b|\w*Ref(<\w+>)? ref\b').hasMatch(takes) &&
            !takes.contains('WidgetRef ref')) {
          continue;
        }
        final body = _between(src, fn.end - 1, '{', '}');
        for (final use in RegExp(r'\bref\b(?!:)').allMatches(body)) {
          // آخر انتظار انتهى قبله: `await ref.read(…)` نفسها لم تنتظر بعد.
          final before = body.substring(0, use.start);
          final said = before.lastIndexOf(RegExp(r'[;{}]\s'));
          final wait = said < 0
              ? -1
              : before.substring(0, said + 1).lastIndexOf('await ');
          if (wait < 0 || before.substring(wait).contains('mounted')) continue;
          final line =
              '\n'.allMatches(src.substring(0, fn.end - 1 + use.start)).length +
                  1;
          late.add('${f.path}:$line');
        }
      }
    }
    expect(late, isEmpty);
  });

  group('a parent who closes the page before it is done', () {
    final noon = DateTime(2026, 12, 6, 12);
    late _Account account;
    late MemoryCloudStore cloud;

    /// ما على الهاتف من تسجيلات الطفل.
    Future<bool> recording(WidgetTester t) async =>
        (await t.runAsync(() async =>
            File(await app.read(recitationStoreProvider).pathFor(child, 112, 1))
                .existsSync()))!;

    Future<void> open(WidgetTester t, String path, Type screen) =>
        openApp(t, 9, noon, path: path, shows: find.byType(screen), also: [
          firebaseReadyProvider.overrideWithValue(true),
          accountRepositoryProvider.overrideWithValue(account),
          cloudStoreProvider.overrideWithValue(cloud),
        ]);

    testWidgets('is still signed in, with the children of the account',
        (t) async {
      account = _Account(signedIn: false);
      cloud = MemoryCloudStore()
        ..children['u1'] = {
          'c1': {
            'cloud_id': 'c1',
            'nickname': 'قمر',
            'birth_year': 2018,
            'birth_month': 1
          }
        };
      await open(t, '/onboarding/account', AccountScreen);
      await t.tap(find.text('لدي حساب'));
      await t.pump();
      await t.enterText(key('email_field'), 'parent@example.com');
      await t.enterText(key('password_field'), 'secret1');
      await t.tap(find.text('الدخول'));
      app.read(routerProvider).go('/welcome');
      await settle(t);
      expect(find.byType(AccountScreen, skipOffstage: false), findsNothing);
      expect(await app.read(accountProvider.future), isNull);

      account.answer.complete();
      await until(t, () => app.read(childrenProvider).valueOrNull?.length == 2);
      expect(app.read(accountProvider).valueOrNull?.uid, 'u1');
      expect(app.read(childrenProvider).valueOrNull?.map((c) => c.nickname),
          ['نجمة', 'قمر']);
      await closeApp(t);
    });

    Future<void> openDashboard(WidgetTester t) async {
      account = _Account();
      cloud = MemoryCloudStore();
      await open(t, '/home', HomeScreen);
      await t.runAsync(() async =>
          File(await app.read(recitationStoreProvider).pathFor(child, 112, 1))
              .writeAsString('صوت'));
      await until(t, () => cloud.children['u1']?.length == 1);
      expect(cloud.children['u1'], hasLength(1));
      expect(await recording(t), isTrue);
      // من «من سيتعلم اليوم؟»، فلا رئيسية تحت اللوحة تعود بها إلى أول التطبيق.
      await goTo(t, '/who');
      expect(find.textContaining('نجمة'), findsOneWidget);
      app.read(routerProvider).push('/parent/dashboard');
      await settle(t);
    }

    testWidgets('still deletes the child everywhere', (t) async {
      await openDashboard(t);
      await t.tap(key('delete_$child'));
      await settle(t);
      expect(
          find.textContaining('من هذا الهاتف ومن حساب الأسرة'), findsOneWidget);
      await t.tap(key('confirm_delete'));
      app.read(routerProvider).go('/who');
      // أُغلقت اللوحة قبل أن يردّ الحذف.
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ParentDashboardScreen, skipOffstage: false),
          findsNothing);

      await until(t, () => cloud.children['u1']!.isEmpty);
      await settle(t);
      expect(cloud.children['u1'], isEmpty);
      expect(await recording(t), isFalse);
      expect(app.read(selectedChildIdProvider), isNull);
      expect(find.textContaining('نجمة'), findsNothing);
      await closeApp(t);
    });

    Future<void> deleteAccount(WidgetTester t) async {
      await openDashboard(t);
      app.read(routerProvider).push('/parent/about');
      await settle(t);
      await t.tap(key('delete_account'));
      await settle(t);
      await t.enterText(key('delete_password'), 'secret1');
      await t.tap(key('confirm_delete_account'));
      await settle(t);
      app.read(routerProvider).pop();
      await settle(t);
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
    }

    testWidgets('still deletes the whole account', (t) async {
      await deleteAccount(t);
      account.answer.complete();
      await sees(t, find.byType(WelcomeScreen));
      expect(cloud.children['u1'], isNull);
      expect(await recording(t), isFalse);
      expect(app.read(selectedChildIdProvider), isNull);
      await closeApp(t);
    });

    testWidgets('is told that the account was not deleted', (t) async {
      await deleteAccount(t);
      account.answer
          .completeError(const AccountException('لا يوجد اتصال بالإنترنت'));
      await sees(t, find.text('لا يوجد اتصال بالإنترنت'));
      expect(cloud.children['u1'], hasLength(1));
      expect(await recording(t), isTrue);
      await closeApp(t);
    });
  });
}
