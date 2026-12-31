import 'dart:async';

import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/account_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/data/sync/sync_service.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/onboarding/account_screen.dart';
import 'package:buraq/features/onboarding/add_child_screen.dart';
import 'package:buraq/features/onboarding/pin_setup_screen.dart';
import 'package:buraq/features/home/who_learns_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

/// حساب الأسرة. و[inside]: دخله هذا الهاتف من قبل.
class _Account extends Fake implements AccountRepository {
  bool inside = true;
  var asked = 0;
  static const _parent = ParentAccount(
      method: SignInMethod.email, email: 'parent@example.com', uid: 'u1');

  @override
  bool get isReal => true;
  @override
  bool get supportsGoogle => false;
  @override
  Future<ParentAccount?> current() async => inside ? _parent : null;
  @override
  Future<ParentAccount> signUpWithEmail(String email, String password) =>
      signInWithEmail(email, password);
  @override
  Future<ParentAccount> signInWithEmail(String email, String password) async {
    asked++;
    inside = true;
    return _parent;
  }
}

/// سحابة لا تجيب حتى [answer]، أو لا يصل إليها الهاتف ([reached]).
class _Cloud extends MemoryCloudStore {
  Completer<void>? answer;
  var reached = true;

  @override
  Future<List<Map<String, dynamic>>> loadChildren(String uid) async {
    if (!reached) throw Exception('unavailable');
    await answer?.future;
    return super.loadChildren(uid);
  }

  /// أتمّ الطفل [lesson] على هاتف آخر للأسرة.
  void learned(String lesson, int stars) =>
      addToChild(children['u1']!.values.first, {
        'progress': {
          lesson: {
            'status': 'done',
            'score': stars,
            'completed_at': '2026-12-05T10:00:00.000'
          }
        }
      });
}

void main() {
  useWholeApp();
  final noon = DateTime(2026, 12, 6, 12);
  late _Account account;
  late _Cloud cloud;
  setUp(() {
    account = _Account();
    cloud = _Cloud();
  });

  Future<void> open(WidgetTester t,
          {String path = '/home',
          Type shows = HomeScreen,
          Future<void> Function()? first}) =>
      openApp(t, 9, noon,
          path: path,
          shows: find.byType(shows),
          also: [
            firebaseReadyProvider.overrideWithValue(true),
            accountRepositoryProvider.overrideWithValue(account),
            cloudStoreProvider.overrideWithValue(cloud),
          ],
          first: first);

  /// ما على هذا الهاتف وصل إلى حساب الأسرة من قبل.
  Future<void> saved() => SyncService(uid: 'u1', store: cloud).pushAll();

  /// في حساب الأسرة طفلان، وليس على هذا الهاتف أحد.
  Future<void> nobodyHere() async {
    await saved();
    final kids = cloud.children['u1']!;
    final hers = kids.values.single;
    kids
      ..clear()
      ..['c1'] = {...hers, 'cloud_id': 'c1'}
      ..['c2'] = {...hers, 'cloud_id': 'c2', 'nickname': 'قمر'};
    await app.read(childRepositoryProvider).delete(child);
  }

  testWidgets('the app opens at once when the cloud does not answer',
      (t) async {
    cloud.answer = Completer();
    await open(t);
    expect(opening, lessThan(const Duration(seconds: 1)));
    cloud.answer!.complete();
    await closeApp(t);
  });

  testWidgets('what the child did on another phone shows when it comes',
      (t) async {
    await open(t, first: () async {
      await saved();
      cloud
        ..learned('ny_s001_q', 3)
        ..answer = Completer();
    });
    int stars() => app.read(selectedChildProvider).value!.stars;
    expect(stars(), 0);
    cloud.answer!.complete();
    await until(t, () {
      // ولا ينتظر الطفل حلقة تدور.
      expect(
          find.byType(CircularProgressIndicator).hitTestable().evaluate().where(
              (e) => (e.widget as CircularProgressIndicator).value == null),
          isEmpty);
      return stars() == 3;
    });
    expect(stars(), 3);
    await closeApp(t);
  });

  testWidgets('and when the app comes back after a while', (t) async {
    await open(t, first: saved);
    int stars() => app.read(selectedChildProvider).value!.stars;
    cloud.learned('ny_s001_q', 3);
    await comeBack(t, noon.add(const Duration(minutes: 1)));
    await settle(t);
    expect(stars(), 0, reason: 'سُئلت السحابة منذ دقيقة');
    final now = DateTime.now().add(const Duration(minutes: 20));
    SyncService.now = () => now;
    addTearDown(() => SyncService.now = DateTime.now);
    await comeBack(t, noon.add(const Duration(minutes: 20)));
    await until(t, () => stars() == 3);
    expect(stars(), 3);
    await closeApp(t);
  });

  group('a phone with nobody on it yet', () {
    testWidgets('waits for the children of the family', (t) async {
      Timer(const Duration(seconds: 3), () => cloud.answer!.complete());
      await open(t, path: '/', shows: WhoLearnsScreen, first: () async {
        await nobodyHere();
        cloud.answer = Completer();
      });
      expect(opening, greaterThan(const Duration(seconds: 3)));
      expect(opening, lessThan(const Duration(seconds: 6)));
      expect(find.textContaining('نجمة'), findsOneWidget);
      expect(find.textContaining('قمر'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('does not wait for ever, and they still come', (t) async {
      await open(t, path: '/onboarding/child', shows: AddChildScreen,
          first: () async {
        await nobodyHere();
        cloud.answer = Completer();
      });
      expect(opening, greaterThan(const Duration(seconds: 7)));
      expect(opening, lessThan(const Duration(seconds: 10)));
      cloud.answer!.complete();
      await sees(t, find.byType(WhoLearnsScreen));
      await closeApp(t);
    });
  });

  group('a parent who signs in on a new phone', () {
    /// يدخل حسابه، والهاتف لا يصل إلى السحابة.
    Future<void> signIn(WidgetTester t, {bool empty = true}) async {
      account.inside = false;
      await open(t, path: '/onboarding/account', shows: AccountScreen,
          first: () async {
        await (empty ? nobodyHere() : saved());
        cloud.reached = false;
      });
      await t.tap(find.text('لدي حساب'));
      await t.pump();
      await t.enterText(key('email_field'), 'parent@example.com');
      await t.enterText(key('password_field'), 'secret1');
      await t.tap(find.text('الدخول'));
      await settle(t);
    }

    testWidgets('is told when the family has not come, and can try again',
        (t) async {
      await signIn(t);
      expect(find.text('لم تصل ملفات أطفالك بعد'), findsOneWidget);
      await t.tap(find.text('حاول مرة أخرى'));
      await settle(t);
      expect(find.byType(AccountScreen), findsOneWidget);
      cloud.reached = true;
      await t.tap(find.text('حاول مرة أخرى'));
      await sees(t, find.byType(PinSetupScreen));
      expect(account.asked, 1, reason: 'دخل حسابه من أول مرة');
      expect(await t.runAsync(app.read(childRepositoryProvider).all),
          hasLength(2));
      await closeApp(t);
    });

    testWidgets('may go on without it', (t) async {
      await signIn(t);
      await t.tap(key('go_on_without'));
      await sees(t, find.byType(PinSetupScreen));
      await closeApp(t);
    });

    testWidgets('or on the phone the children already use, goes on at once',
        (t) async {
      await signIn(t, empty: false);
      await sees(t, find.byType(PinSetupScreen));
      await closeApp(t);
    });
  });
}
