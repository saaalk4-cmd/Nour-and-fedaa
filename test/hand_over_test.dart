import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/who_learns_screen.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

final _noon = DateTime(2026, 12, 6, 12);

/// «سلّم الهاتف لطفلك»: «براق» وحده على الشاشة، حتى يستعيد ولي الأمر هاتفه.
void main() {
  useWholeApp();

  /// لوحة ولي الأمر، وقد كُتب رمزها من شاشة الطفل. و[alone]: الهاتف معه الآن.
  Future<void> openDashboard(WidgetTester t, {bool alone = false}) async {
    await openApp(t, 6, _noon, shows: find.byType(HomeScreen));
    screenPin.alone = alone;
    app.read(routerProvider).push('/parent');
    await settle(t);
    for (final d in '1234'.split('')) {
      await t.tap(find.byKey(ValueKey('key_$d')));
      await t.pump();
    }
    await settle(t);
    expect(find.byType(ParentDashboardScreen), findsOneWidget);
  }

  testWidgets('a family without a child has nobody to hand it to', (t) async {
    await openDashboard(t);
    expect(key('hand_over'), findsOneWidget);
    await t.runAsync(() => app.read(childRepositoryProvider).delete(child));
    app.invalidate(childrenProvider);
    await settle(t);
    expect(key('hand_over'), findsNothing);

    // وإن كان وحده على الشاشة فلا بد من طريق إلى الخروج.
    screenPin.alone = true;
    await t.pump(const Duration(seconds: 1));
    expect(key('take_back'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('the phone is with the child once its owner agrees', (t) async {
    await openDashboard(t);
    await t.tap(key('hand_over'));
    await t.pump(const Duration(seconds: 3));
    expect(screenPin.asks, isTrue);
    expect(find.byType(ParentDashboardScreen), findsOneWidget,
        reason: 'لم يوافق بعد');

    screenPin.agree();
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(app.read(routerProvider).canPop(), isFalse,
        reason: 'لوحة ولي الأمر تحت شاشة الطفل');
    await closeApp(t);
  });

  testWidgets('with more than one child, whose turn it is comes first',
      (t) async {
    await openDashboard(t);
    await t.runAsync(() => app.read(childRepositoryProvider).add(ChildDraft(
        nickname: 'يوسف', birthYear: DateTime.now().year - 9, birthMonth: 1)));
    app.invalidate(childrenProvider);
    await settle(t);
    await t.tap(key('hand_over'));
    screenPin.agree();
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(find.byType(WhoLearnsScreen), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('the parent takes it back behind the PIN', (t) async {
    await openDashboard(t, alone: true);
    expect(key('hand_over'), findsNothing);
    await t.tap(key('take_back'));
    await settle(t);
    expect(screenPin.alone, isFalse);
    expect(find.byType(ParentDashboardScreen), findsOneWidget);
    expect(key('take_back'), findsNothing);
    expect(key('hand_over'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('or the way the phone itself says', (t) async {
    await openDashboard(t, alone: true);
    expect(key('take_back'), findsOneWidget);
    screenPin.alone = false;
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(key('hand_over'), findsOneWidget);
    expect(find.byType(ParentDashboardScreen), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('a phone that will not says so', (t) async {
    await openDashboard(t);
    screenPin.refuses = true;
    await t.tap(key('hand_over'));
    await settle(t);
    expect(find.text('لم يقبل الهاتف الآن، حاول مرة أخرى'), findsOneWidget);
    await closeApp(t);
  });

  // ثبّته صاحب الهاتف من قائمة التطبيقات في أندرويد: لا ينهيه التطبيق.
  testWidgets('nor when only its owner can take it back', (t) async {
    await openDashboard(t, alone: true);
    screenPin.refuses = true;
    await t.tap(key('take_back'));
    await settle(t);
    expect(find.text('استعده من الهاتف نفسه، كما ثبّتَّه'), findsOneWidget);
    expect(key('take_back'), findsOneWidget);
    await closeApp(t);
  });
}
