import 'dart:async';
import 'dart:io';

import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/first_sight.dart';
import 'package:buraq/core/widgets/lantern_note.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/features/boot/boot_screen.dart';
import 'package:buraq/features/home/garden_screen.dart';
import 'package:buraq/features/home/graduation_screen.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/time_up_screen.dart';
import 'package:buraq/features/home/who_learns_screen.dart';
import 'package:buraq/features/onboarding/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';
import 'helpers/opened.dart';
import 'helpers/phone_bars.dart';
import 'helpers/shown.dart';
import 'helpers/whole_app.dart';

/// أول ما يراه من فتح التطبيق: علامة براق التي يعرضها أندرويد من أول لمسة، ثم أول
/// صفحة وقد اكتملت. لا علامة ثانية بينهما، ولا حلقة تدور، ولا مكان صورة فارغ.
void main() {
  test('before the app draws, Android shows its cream and its mark', () {
    // ما كُتب مرتين: لون التطبيق وعلامته، هنا ولأندرويد.
    String res(String file) => File('tool/ci/res/$file').readAsStringSync();
    double number(String of, String name) => double.parse(
        RegExp('android:$name="([0-9.]+)(dp|%)"').firstMatch(of)![1]!);
    final cream = AppColors.cream.toARGB32() & 0xFFFFFF;
    expect(res('values/styles.xml'),
        contains('name="cream">#${cream.toRadixString(16).toUpperCase()}<'));

    const mark = BootScreen.mark;
    final old = res('drawable/first_sight.xml');
    expect(number(old, 'width'), mark.width);
    expect(number(old, 'height'), closeTo(mark.height, 0.5));
    final new_ = res('drawable/first_sight_icon.xml');
    double drawn(String side) => 288 * (1 - number(new_, side) / 50);
    expect(drawn('insetLeft'), closeTo(mark.width, 0.5));
    expect(drawn('insetTop'), closeTo(mark.height, 0.5));
    // لا يُقصّ منها شيء.
    expect(Offset(mark.width, mark.height).distance, lessThan(192));
  });

  useWholeApp();
  // صور الاختبار السابق ليست على هاتف يُفتح فيه التطبيق.
  setUp(() => imageCache
    ..clear()
    ..clearLiveImages());

  final noon = DateTime(2026, 12, 6, 12);
  const parent = ParentAccount(method: SignInMethod.email, email: 'a@b.c');
  final family = accountProvider.overrideWith((_) async => parent);
  final home = find.byType(HomeScreen);

  bool drawn(WidgetTester t) => t.binding.sendFramesToEngine;

  /// كل ما في الصفحة، بلا ترتيب. والفانوس ترمش عينه، فالصور عددها.
  List<String> page() => [
        for (final e
            in find.byWidgetPredicate((w) => shown(w) != null).evaluate())
          e.widget is Image ? 'صورة' : shown(e.widget)!,
      ]..sort();

  /// أول ما يرسمه التطبيق، فتختفي علامة أندرويد.
  Future<List<String>> firstSight(WidgetTester t) async {
    await until(t, () => drawn(t), step: 16);
    await t.pump();
    expect(find.byWidget(BootScreen.mark), findsNothing);
    expect(
        find.byWidgetPredicate(
            (w) => w is CircularProgressIndicator && w.value == null),
        findsNothing);
    final pictures = t.widgetList<RawImage>(find.byType(RawImage));
    expect(pictures, isNotEmpty);
    expect(pictures.where((p) => p.image == null), isEmpty,
        reason: 'pictures that have not come');
    return page();
  }

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age the first thing drawn is the whole home',
        (t) async {
      late List<String> first;
      await openApp(t, age, noon,
          shows: home,
          also: [family],
          opens: () async => first = await firstSight(t));
      expect(first, page());
      await closeApp(t);
    });
  }

  testWidgets('a new family begins with the welcome', (t) async {
    await openApp(t, 9, noon, shows: home, opens: () async {
      await firstSight(t);
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
    await closeApp(t);
  });

  testWidgets('two children see both their names at once', (t) async {
    await openApp(t, 9, noon,
        shows: home,
        also: [family],
        first: () => app.read(childRepositoryProvider).add(
            const ChildDraft(nickname: 'قمر', birthYear: 2020, birthMonth: 1)),
        opens: () async {
          await firstSight(t);
          expect(find.byType(WhoLearnsScreen), findsOneWidget);
          expect(find.textContaining('نجمة'), findsOneWidget);
          expect(find.textContaining('قمر'), findsOneWidget);
        });
    await closeApp(t);
  });

  testWidgets('whose time is over sees that first, not the home', (t) async {
    await openApp(t, 9, noon, shows: home, also: [family], used: 700,
        opens: () async {
      await firstSight(t);
      expect(find.byType(TimeUpScreen), findsOneWidget);
    });
    await closeApp(t);
  });

  testWidgets('who grew up is greeted first', (t) async {
    await openApp(t, 9, noon,
        shows: home,
        also: [family],
        first: () => wasYounger(9),
        opens: () async {
          await firstSight(t);
          expect(find.byType(GraduationScreen), findsOneWidget);
        });
    await closeApp(t);
  });

  // أندرويد يرفع علامته مع أول رسمة للتطبيق. فإن كانت الصفحة نفسها بقيت الشاشة
  // فارغة حتى يرسمها الهاتف: ثانيتان على محاكي أندرويد 16.
  for (final (name, screen) in [
    ('a phone', const Size(360, 760)),
    ('a tablet', const Size(1280, 800)),
  ]) {
    testWidgets('on $name the mark stays until the page is drawn', (t) async {
      t.view.padding = t.view.viewPadding = phoneBars;
      await openApp(t, 9, noon, shows: home, also: [family], screen: screen,
          opens: () async {
        await until(t, () => drawn(t), step: 16);
        await t.pump();
        final sight = await photo(t);
        const cream = AppColors.cream, gold = Color(0xFFDDAF68);
        // حدّ العلامة خليط من اللونين.
        bool mixed(double c, double a, double b) => c > a - .03 && c < b + .03;
        var mark = Rect.zero, other = 0;
        for (var dot = 0; dot < sight.width * sight.height; dot++) {
          final color = sight[dot];
          if (color == cream) continue;
          if (!mixed(color.r, gold.r, cream.r) ||
              !mixed(color.g, gold.g, cream.g) ||
              !mixed(color.b, gold.b, cream.b)) {
            other++;
          }
          final spot = Offset(dot % sight.width / 2, dot ~/ sight.width / 2) &
              const Size(0.5, 0.5);
          mark = mark.isEmpty ? spot : mark.expandToInclude(spot);
        }
        expect(other, 0, reason: 'dots of something else');
        // حيث يرسمها أندرويد، وبمقاسها.
        expect(mark.width, closeTo(BootScreen.mark.width, 2));
        expect(
            (mark.center - screen.center(Offset.zero)).distance, lessThan(1));

        await t.pump();
        expect(find.byWidget(BootScreen.mark), findsNothing);
        expect(await photo(t).then((p) => p[0]), isNot(cream));
      });
      await closeApp(t);
    });
  }

  testWidgets('a mark whose picture does not come keeps nobody waiting',
      (t) async {
    addTearDown(t.view.reset);
    t.view.padding = t.view.viewPadding = phoneBars;
    await t.pumpWidget(const MaterialApp(
        home: FirstSight(mark: BootScreen.mark, child: Text('الصفحة'))));
    await t.pump();
    expect(drawn(t), isTrue);
    expect(find.byWidget(BootScreen.mark), findsNothing);
  });

  testWidgets('the first page is there at once, and the next ones slide in',
      (t) async {
    await openApp(t, 9, noon, shows: home, also: [family], opens: () async {
      await until(t, () => home.evaluate().isNotEmpty, step: 16);
      await t.pump();
      expect(find.byType(BootScreen), findsNothing);
    });
    app.read(routerProvider).push('/achievements');
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(home, findsOneWidget);
    await t.pump(const Duration(milliseconds: 500));
    expect(home, findsNothing);
    await closeApp(t);
  });

  testWidgets('a tap on the mark does not open what is behind it', (t) async {
    await openApp(t, 9, noon, shows: home, also: [family], opens: () async {
      final garden = key('open_garden');
      await until(t, () => garden.evaluate().isNotEmpty, step: 16);
      expect(drawn(t), isFalse);
      await t.tap(garden, warnIfMissed: false);
      await firstSight(t);
      await settle(t);
      expect(find.byType(GardenScreen), findsNothing);
      await t.tap(garden);
      await settle(t);
      expect(find.byType(GardenScreen), findsOneWidget);
    });
    await closeApp(t);
  });

  testWidgets('who waits long sees the mark of the app itself', (t) async {
    final answer = Completer<ParentAccount?>();
    await openApp(t, 9, noon,
        shows: home, also: [accountProvider.overrideWith((_) => answer.future)],
        opens: () async {
      await t.pump(const Duration(milliseconds: 1500));
      expect(drawn(t), isFalse);
      await t.pump(const Duration(seconds: 1));
      expect(drawn(t), isTrue);
      expect(find.byWidget(BootScreen.mark), findsOneWidget);
      answer.complete(parent);
    });
    await closeApp(t);
  });

  testWidgets('a home whose cards are late shows its greeting', (t) async {
    await openApp(t, 9, noon, shows: home, also: [family], opens: () async {
      app.delay({dailyLimitProvider});
      final greeting = key('day_greeting');
      await until(t, () => greeting.evaluate().isNotEmpty, step: 5);
      await t.pump(const Duration(seconds: 1));
      expect(drawn(t), isFalse);
      await t.pump(const Duration(seconds: 1));
      expect(drawn(t), isTrue);
      expect(greeting, findsOneWidget);
      expect(key('open_garden'), findsNothing);
      app.arrive();
    });
    await closeApp(t);
  });

  testWidgets('an app that cannot begin says so before anything else',
      (t) async {
    await openApp(t, 9, noon,
        shows: home,
        also: [family],
        first: () async => storage = Storage.broken,
        opens: () async {
          await firstSight(t);
          expect(find.byType(LanternNote), findsOneWidget);
          storage = Storage.works;
          await t.tap(key('read_again'));
        });
    await closeApp(t);
  });
}
