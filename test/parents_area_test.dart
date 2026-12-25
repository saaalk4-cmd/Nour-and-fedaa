import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/lesson/choose_step.dart';
import 'package:buraq/features/onboarding/level_check_screen.dart';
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
      final now = t.widget<Text>(key('continue_title')).data;
      // كما تظهر لمن يفتحها من جديد.
      await goTo(t, '/who');
      await goTo(t, '/home');
      expect(t.widget<Text>(key('continue_title')).data, now);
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
