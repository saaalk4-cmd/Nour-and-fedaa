/// ما يبلغه الطفل بعد أيام، ولا يراه من فتح التطبيق اليوم: يوم كامل، وهدف تحقق،
/// وحديقة امتلأت، وحرف كُتب، ولوحة اكتملت، وفانوس تمّ نوره، ومنهج انتهى.
library;

import 'dart:io';

import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/coloring.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/family_challenge.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/domain/halfway.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/home/time_up_screen.dart';
import 'package:buraq/features/home/tween_home.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:buraq/features/trace/trace_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'whole_app.dart';

/// يحفظ [text] في هاتف الطفل باسم [name].
Future<void> _keep(String name, String text) =>
    app.read(settingsRepositoryProvider).write(name, text);

Future<void> _tap(WidgetTester t, String name) async {
  if (key(name).evaluate().isEmpty) {
    await t.scrollUntilVisible(key(name), 100,
        scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(key(name));
  await t.pump();
  await t.tap(key(name));
  await settle(t);
}

/// القصاصات التي تتساقط أمام الكلام ثم تذهب.
Future<void> _afterTheConfetti(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await settle(t);
}

/// ما خرج منه الطفل اليوم في نصفه، لكل عمر.
const _halfway = {
  3: {'/lesson/bs_s010_t': Stop(1), '/lesson/bs_s041_q': Stop(1, ayah: 2)},
  6: {'/lesson/a2_ar_05': Stop(2), '/story/s_dove_ant': Stop(2)},
  9: {
    '/lesson/ny_s001_q': Stop(0, ayah: 2),
    '/lesson/ny_ar_01': Stop(2, done: true),
  },
};

Future<void> Function() leftHalfway(int age) => () => _keep(
    Halfway.key(child),
    _halfway[age]!
        .entries
        .fold(Halfway(DateTime.now()),
            (kept, e) => kept.put(e.key.substring(1), e.value))
        .encode());

Future<void> Function(WidgetTester t, Look look) goesOn(int age) =>
    (t, look) async {
      for (final path in _halfway[age]!.keys) {
        await goTo(t, path);
        expect(key('from_the_start'), findsOneWidget);
        await look('$path من حيث توقف');
      }
    };

/// جمعة، وغدًا يوم عرفة: لكل منهما بطاقة في الرئيسية.
final fridayBeforeArafah = DateTime(2027, 5, 14, 12);

/// صلّى الخمس، وأتمّ تحدّي الجمعة، وحقّقت الأسرة هدف أسبوعها.
Future<void> aFullDay() async {
  var prayers = const PrayerLog();
  for (final p in Prayer.values) {
    prayers = prayers.toggle(PrayerClock.now(), p);
  }
  await _keep(PrayerLog.key(child), prayers.encode());
}

List<Override> itsWins() => [
      childActivityProvider.overrideWith((_) async =>
          const ChildActivity(today: 3, streak: 9, badges: {'friday_star'})),
      familyChallengeProvider.overrideWith(
          (_) async => const FamilyChallenge(done: 6, goal: 6, kids: 2)),
    ];

Future<void> dayWon(WidgetTester t, Look look) async {
  await sees(t, key('prayer_all_done'));
  await look('رئيسية يوم كامل');
}

/// كل مناسبة في يومها: يفعل أعمالها كلها، ثم يعود إلى الرئيسية فيرى بطاقتها.
Future<void> occasionsKept(WidgetTester t, Look look) async {
  final all = await t.runAsync(() => app.read(allOccasionsProvider.future));
  for (final o in all!) {
    setClocks(o.datesIn(1448)!.last);
    await goTo(t, '/occasion/${o.id}');
    for (var i = 0; i < o.deeds.length; i++) {
      await _tap(t, 'occasion_deed_$i');
    }
    await t.scrollUntilVisible(key('occasion_all_done'), 100,
        scrollable: find.byType(Scrollable).first);
    await _afterTheConfetti(t);
    await look('${o.title} بأعمالها كلها');
    await goTo(t, '/home');
    await t.scrollUntilVisible(key('occasion_card'), 100,
        scrollable: find.byType(Scrollable).first);
    await look('الرئيسية في ${o.title}');
  }
}

/// معه نجوم درس واحد.
Future<void> aFewStars() => app
    .read(progressRepositoryProvider)
    .complete(childId: child, lessonId: 'a2_ar_01', stars: 3);

/// يشتري من الحديقة، ثم يعيد ما اشتراه، ثم تمتلئ.
Future<void> gardenPlayed(WidgetTester t, Look look) async {
  // صف المتجر يُمرَّر إلى جانبيه.
  Future<void> pick(String item) async {
    t
        .state<ScrollableState>(find.byWidgetPredicate(
            (w) => w is Scrollable && w.axis == Axis.horizontal))
        .position
        .jumpTo(0);
    await t.pump();
    await _tap(t, 'shop_$item');
  }

  await goTo(t, '/garden');
  await pick('lantern');
  await look('الحديقة: لا تكفي نجومه');
  await pick('bush');
  await pick('bush');
  await look('الحديقة: اشترى');
  final thing = await t.startGesture(t.getCenter(key('garden_item_0')));
  for (var i = 0; i < 40; i++) {
    await thing.moveBy(const Offset(0, 12));
    await t.pump(const Duration(milliseconds: 16));
  }
  await look('الحديقة: يعيده');
  await thing.up();
  await settle(t);
  await look('الحديقة: أعاده');
  await goTo(t, '/home');
  await t.runAsync(() => _keep(
      GardenWorld.key(child),
      GardenWorld(items: [
        for (var i = 0; i < GardenWorld.maxItems; i++)
          PlacedItem('bush', 0.1 + i % 8 * 0.11, 0.3 + i ~/ 8 * 0.13),
      ]).encode()));
  await goTo(t, '/garden');
  await pick('bush');
  await look('الحديقة امتلأت');
}

/// هدف من كل نوع، ثم هدف تحقق.
Future<void> goalsReached(WidgetTester t, Look look) async {
  final today = goalNow();
  MonthlyGoal goal(GoalKind kind) => MonthlyGoal(
      kind: kind,
      target: 5,
      month: monthKey(today),
      text: kind == GoalKind.custom ? 'أصلّي السنن الرواتب كل يوم' : null);
  var reached = goal(GoalKind.custom);
  for (var d = 1; d <= 5; d++) {
    reached = reached.checkIn(DateTime(today.year, today.month, d));
  }
  for (final (what, goal) in [
    ('دروس', goal(GoalKind.lessons)),
    ('أيام', goal(GoalKind.days)),
    ('تحقق', reached),
  ]) {
    await goTo(t, '/home');
    await t.runAsync(() => _keep(goalKey(child), goal.encode()));
    app.invalidate(myGoalProvider);
    await goTo(t, '/goal');
    await sees(t, key('goal_progress'));
    await look('هدفي: $what');
  }
}

/// يكتب حرف الألف: ينزل بإصبعه على جانب منه ثم على جانبه الآخر.
Future<void> letterWritten(WidgetTester t, Look look) async {
  await goTo(t, '/trace/0');
  await sees(t, key('trace_canvas'));
  final grid = app.read(glyphShapeProvider('ا')).value!.grid;
  final canvas = t.getRect(key('trace_canvas'));
  for (final side in [0.3, 0.7]) {
    final path = [
      for (var y = 0; y < grid.n; y++)
        if ([
          for (var x = 0; x < grid.n; x++)
            if (grid.mask[y * grid.n + x]) x + 0.5
        ]
            case final row when row.isNotEmpty)
          canvas.topLeft +
              Offset(row.first + (row.last - row.first) * side, y + 0.5) *
                  (canvas.width / grid.n),
    ];
    final finger = await t.startGesture(path.first);
    for (final at in path) {
      await finger.moveTo(at);
    }
    await finger.up();
  }
  await sees(t, key('trace_done'));
  await _afterTheConfetti(t);
  await look('حرف كُتب');
}

/// لوحة بقيت منها قطعة، فيلوّنها.
Future<void> pictureFinished(WidgetTester t, Look look) async {
  final page = coloringPageById('crescent')!;
  final map = await t.runAsync(
      () async => RegionMap.parse(await File(page.regions).readAsBytes()));
  final last = map!.at(0.5, 0.5);
  await t.runAsync(() => _keep(
      ColoringBook.key(child),
      const ColoringBook()
          .withPage(
              page.id,
              PageFills(fills: {
                for (var id = 1; id <= map.count; id++)
                  if (id != last && id != map.background) id: 2,
              }))
          .encode()));
  await goTo(t, '/coloring/${page.id}');
  await _tap(t, 'coloring_canvas');
  await sees(t, key('coloring_done'));
  await look('لوحة اكتملت');
}

/// سور في كل حال: تمّ نورها، وفي وسطها، وحان وقت مراجعتها.
Future<void> itsSurahs() async {
  final hifz = app.read(hifzRepositoryProvider), now = DateTime.now();
  for (var d = 0; d < 7; d++) {
    await hifz.practiced(child, [112], now: now.subtract(Duration(days: d)));
  }
  await hifz.practiced(child, [78], parts: [0, 1, 2]);
  await app.read(progressRepositoryProvider).complete(
      childId: child,
      lessonId: 'bs_s011_q',
      stars: 3,
      now: now.subtract(const Duration(days: 20)));
}

Future<void> surahsInEveryState(WidgetTester t, Look look) async {
  await goTo(t, '/hifz');
  await look('سماء الحفظ: سورة تنتظر المراجعة');
  for (final (surah, state) in const [
    (112, 'تمّ نورها'),
    (78, 'أتمّ بعض مقاطعها'),
    (108, 'حان وقت مراجعتها'),
  ]) {
    await _tap(t, 'hifz_$surah');
    await sees(t, key('sheet_days'));
    await look('سورة $state');
    await goTo(t, '/home');
    await goTo(t, '/hifz');
  }
  await goTo(t, '/hifz/112');
  await _tap(t, 'practice_cover');
  await look('يقرأ من حفظه');
}

/// الهاتف مع الطفل، و«براق» وحده على الشاشة.
Future<void> handedOver(WidgetTester t, Look look) async {
  screenPin.alone = true;
  await goTo(t, '/parent/dashboard');
  await sees(t, key('take_back'));
  await look('الهاتف مع الطفل');
}

/// انتهى وقت اليوم.
Future<void> timeUp(WidgetTester t, Look look) async {
  usage.today = 700;
  app.read(todaySecondsProvider.notifier).state = 700;
  await goTo(t, '/home');
  expect(find.byType(TimeUpScreen), findsOneWidget);
  await look('انتهى وقت اليوم');
}

/// أتمّ وحدة كاملة، ثم المنهج كله.
Future<void> unitDone(WidgetTester t, Look look) async {
  final course = (await t.runAsync(
      () => app.read(sessionRepositoryProvider).forLevel(CourseLevel.atfal)))!;
  final unit = course.where((s) => s.unit == course.first.unit);
  await t.runAsync(() async {
    for (final s in unit) {
      for (final id in s.lessons) {
        await app
            .read(progressRepositoryProvider)
            .complete(childId: child, lessonId: id, stars: 3);
      }
    }
  });
  await goTo(t, '/session/${unit.last.n}');
  await sees(t, key('unit_done'));
  await look('أتمّ وحدة');
}

List<Override> courseDone() =>
    [courseDoneProvider.overrideWith((_) async => true)];

Future<void> endOfTheCourse(WidgetTester t, Look look) async {
  await sees(t, key('course_done_card'));
  await look('أتمّ المنهج كله');
}

/// «ركن الاستماع» من أول لمسة إلى آخر الليل. (الصوت نفسه في اختباراته.)
class _Quiet extends ListeningPlayer {
  void show(Listening now) => state = now;

  @override
  Listening build() => const Listening();
}

List<Override> quietNight() => [listeningProvider.overrideWith(_Quiet.new)];

Future<void> heardAtNight(WidgetTester t, Look look) async {
  await goTo(t, '/listen');
  final player = app.read(listeningProvider.notifier) as _Quiet;
  final shelf = app.read(listeningShelfProvider).value!;
  for (final (what, step, waiting) in const [
    ('ينتظر الصوت', ListeningStep.playing, true),
    ('يُسمع', ListeningStep.playing, false),
    ('متوقف', ListeningStep.paused, false),
    ('انتهى', ListeningStep.ended, false),
    ('تعذّر الصوت', ListeningStep.failed, false),
  ]) {
    player.show(Listening(
        queue: shelf.surahs,
        step: step,
        waiting: waiting,
        heard: 0.4,
        until: DateTime(2026, 12, 6, 22, 30)));
    // حتى يهدأ ما يخفت ويضيء.
    await t.pump(const Duration(seconds: 2));
    await look('ركن الاستماع: $what');
  }
}
