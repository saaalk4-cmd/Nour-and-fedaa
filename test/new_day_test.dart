import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/co_play.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/features/hifz/hifz_sky_screen.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/home_shared.dart';
import 'package:buraq/features/home/time_up_screen.dart';
import 'package:buraq/features/home/tween_home.dart';
import 'package:buraq/features/lesson/co_play_card.dart';
import 'package:buraq/features/occasions/occasion_screens.dart';
import 'package:buraq/features/ramadan/ramadan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/every_screen.dart';
import 'helpers/whole_app.dart';

/// ليلة الجمعة، وصباحها.
final _night = DateTime(2026, 12, 24, 21), _friday = DateTime(2026, 12, 25, 8);

/// ما على الشاشة مما يحفظ شيئًا (إجابة، أو مكانًا في قائمة)، وما يحيط به منها.
List<({State state, State? inside})> _kept(WidgetTester t) {
  final all = <({State state, State? inside})>[];
  void walk(Element e, State? inside) {
    if (e is StatefulElement) {
      all.add((state: e.state, inside: inside));
      inside = e.state;
    }
    e.visitChildren((child) => walk(child, inside));
  }

  walk(t.binding.rootElement!, null);
  return all;
}

/// يبقى التطبيق في ذاكرة الهاتف أيامًا، فمن تركه ليلًا وعاد صباحًا لم يفتحه من
/// جديد: ومع ذلك يبدأ يومه جديدًا.
void main() {
  useWholeApp();

  Future<PrayerLog> prayers(WidgetTester t) async => PrayerLog.decode(
      await t.runAsync<String?>(() =>
          app.read(settingsRepositoryProvider).read(PrayerLog.key(child))),
      now: _friday);

  testWidgets('the prayers of yesterday stay in yesterday', (t) async {
    await openApp(t, 9, _night, shows: key('prayer_fajr'));
    for (final (i, p) in Prayer.values.indexed) {
      await t.tap(key('prayer_${p.name}'));
      await sees(t, find.text('${i + 1}/5'));
    }

    await comeBack(t, _friday);
    expect(find.text('0/5'), findsOneWidget);
    expect(key('prayer_all_done'), findsNothing);
    await t.tap(key('prayer_fajr'));
    await sees(t, find.text('1/5'));
    final log = await prayers(t);
    expect(log.fullOn(_night), isTrue);
    expect(log.countOn(_friday), 1);
    await closeApp(t);
  });

  String greeting(WidgetTester t) => t.widget<Text>(key('day_greeting')).data!;

  for (final age in [6, 9, 13]) {
    testWidgets('at age $age the home of last night is a morning home, at once',
        (t) async {
      await openApp(t, age, _night, shows: key('open_listening'));
      expect(greeting(t), DayPart.night.line);
      expect(key('friday_challenge'), findsNothing);
      final below = t.element(find.byType(FamilyChallengeCard));

      await comeBack(t, _friday);
      expect(greeting(t), DayPart.morning.line);
      expect(key('open_listening'), findsNothing);
      expect(key('friday_challenge'), findsOneWidget);
      // لا دائرة انتظار، ولا رئيسية تُبنى من أولها.
      expect(t.element(find.byType(FamilyChallengeCard)), same(below));
      await closeApp(t);
    });

    testWidgets('at age $age an open home follows the hours, where it was',
        (t) async {
      final day = DateTime(2026, 12, 23, 16, 59);
      await openApp(t, age, day,
          shows: key('day_greeting'), screen: const Size(400, 800));
      final list = t.state<ScrollableState>(find.byType(Scrollable).first);
      list.position.jumpTo(120);
      await t.pump();
      expect(key('open_listening'), findsNothing);

      await passes(t, day.copyWith(hour: 17, minute: 0));
      expect(greeting(t), DayPart.evening.line);
      await sees(t, key('open_listening'));
      await passes(t, day.copyWith(hour: 20, minute: 0));
      expect(greeting(t), DayPart.night.line);
      expect(
          t.state<ScrollableState>(find.byType(Scrollable).first), same(list));
      expect(list.position.pixels, 120);
      await closeApp(t);
    });
  }

  // لا فانوس في رئيسية المراهقين.
  for (final age in [3, 6, 9]) {
    testWidgets('at age $age the lantern sleeps and wakes with the day',
        (t) async {
      await openApp(t, age, _night, shows: find.byType(GreetingMascot));
      MascotPose pose() => t
          .widget<Mascot>(find.descendant(
              of: find.byType(GreetingMascot), matching: find.byType(Mascot)))
          .pose;
      expect(pose(), MascotPose.sleep);
      await comeBack(t, _friday);
      expect(pose(), MascotPose.wave);
      await closeApp(t);
    });
  }

  testWidgets('the moon of a toddler calls him in the evening', (t) async {
    await openApp(t, 3, DateTime(2026, 12, 23, 16, 59),
        shows: key('routine_listen'));
    double moon() => t
        .widget<Breathing>(find.descendant(
            of: key('routine_listen'), matching: find.byType(Breathing)))
        .amount;
    expect(moon(), 0);
    await passes(t, DateTime(2026, 12, 23, 17));
    expect(moon(), greaterThan(0));
    await closeApp(t);
  });

  testWidgets('a toddler who rested last night plays again this morning',
      (t) async {
    await openApp(t, 3, _night, shows: key('routine_listen'));
    app.read(toddlerSittingProvider.notifier).state = toddlerLessonsPerSitting;
    await comeBack(t, _friday);
    expect(app.read(toddlerSittingProvider), 0);
    await closeApp(t);
  });

  testWidgets('the time of yesterday does not close this morning', (t) async {
    await openApp(t, 9, _night, used: 600, shows: find.byType(TimeUpScreen));
    usage.today = 0;
    final ticks = usage.ticks;
    await comeBack(t, _friday);
    await sees(t, key('day_greeting'));
    expect(find.byType(TimeUpScreen), findsNothing);
    // فور عودته، لا بعد أن يزيد العدّاد (كل 15 ثانية).
    expect(usage.ticks, ticks);
    await closeApp(t);
  });

  testWidgets('the sky left open last night shows what is due this morning',
      (t) async {
    await openApp(t, 9, _night,
        path: '/hifz', shows: find.byType(HifzSkyScreen));
    work.again.clear();
    await comeBack(t, _friday);
    await settle(t);
    expect(work.again, contains(hifzSkyProvider(child)));
    await closeApp(t);
  });

  testWidgets('what is counted for the day is counted again, once a day',
      (t) async {
    await openApp(t, 9, _night, shows: key('open_listening'));
    work.again.clear();
    await comeBack(t, _night.add(const Duration(hours: 1)));
    await settle(t);
    expect(work.again, isEmpty);

    // في الليلة التالية، و«ركن الاستماع» على الرئيسية أيضًا.
    await comeBack(t, DateTime(2026, 12, 25, 21));
    await settle(t);
    expect(
        work.again,
        containsAll([
          selectedChildProvider, // عمره وفئته
          dueReviewProvider,
          childActivityProvider,
          familyChallengeProvider,
          hifzSkyProvider(child),
          todayOccasionProvider,
          ramadanStartProvider,
          familySyncProvider,
          reminderBootProvider,
          reportsBootProvider,
          contentPauseBootProvider,
          offlinePrefetchProvider,
        ]));
    await closeApp(t);
  });

  testWidgets('the week of prayers left open begins with the new day',
      (t) async {
    await openApp(t, 9, _night,
        path: '/prayers', shows: key('prayer_2026-12-24_fajr'));
    expect(key('prayer_2026-12-25_fajr'), findsNothing);
    await comeBack(t, _friday);
    await t.tap(key('prayer_2026-12-25_fajr'));
    await settle(t);
    expect((await prayers(t)).countOn(_friday), 1);
    await closeApp(t);
  });

  testWidgets('Ramadan left open is a day older', (t) async {
    await openApp(t, 9, DateTime(2027, 2, 12, 21),
        shows: find.text('اليوم 5 من رمضان'));
    await comeBack(t, DateTime(2027, 2, 13, 8));
    expect(find.text('اليوم 6 من رمضان'), findsOneWidget);

    app.read(routerProvider).go('/ramadan');
    await settle(t);
    await comeBack(t, DateTime(2027, 2, 14, 8));
    expect(find.text('اليوم 7 من رمضان'), findsOneWidget);
    await closeApp(t);
  });

  Future<void> stay(WidgetTester t, int age, Iterable<String> screens) async {
    final lost = <String>[];
    for (final (i, path) in screens.indexed) {
      app.read(routerProvider).go(path);
      await settle(t);
      final before = _kept(t);
      await passes(t, DateTime(2026, 12, 7 + i));
      await settle(t);
      lost.addAll([
        for (final k in before)
          if (!k.state.mounted && (k.inside?.mounted ?? true))
            '$path: ${k.state.widget}'
      ]);
    }
    expect(lost, isEmpty, reason: lost.join('\n'));
    await closeApp(t);
  }

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age midnight takes nothing from an open screen',
        (t) async {
      await openApp(t, age, DateTime(2026, 12, 6, 23, 59),
          shows: find.byType(HomeScreen));
      await stay(t, age, screensForAge(age));
    });
  }

  testWidgets('midnight takes nothing from the other screens', (t) async {
    await openApp(t, 9, DateTime(2026, 12, 6, 23, 59),
        shows: find.byType(HomeScreen));
    // أسبوع الصلاة يزيد يومًا ويترك أقدم أيامه.
    await stay(t, 9, screensForAll(child).where((path) => path != '/prayers'));
  });

  testWidgets('midnight does not silence a story heard in bed', (t) async {
    AssetLessonAudio.silent = false; // وإلا انتهت كل قصة لحظة بدئها
    addTearDown(() => AssetLessonAudio.silent = true);
    await openApp(t, 9, DateTime(2026, 12, 24, 23, 59),
        path: '/listen', shows: key('listen_s_dove_ant'));
    await t.tap(key('listen_s_dove_ant'));
    await until(t, () => phone.sounding.isNotEmpty);
    final story = app.read(listeningProvider).now;
    final opened = phone.opened.length;

    await passes(t, DateTime(2026, 12, 25));
    await settle(t);
    final now = app.read(listeningProvider);
    expect(now.step, ListeningStep.playing);
    expect(now.now, story);
    expect(phone.opened, hasLength(opened));
    expect(phone.sounding, isNotEmpty);
    await closeApp(t);
  });
}
