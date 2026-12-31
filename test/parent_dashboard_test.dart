import 'dart:async';
import 'dart:io';

import 'package:buraq/core/widgets/usage_tracker.dart';
import 'package:buraq/core/widgets/when_ready.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/data/notifications/reminder_scheduler.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// سجل الوقت، يُعرف منه متى انتهى كل ما بدأه العدّاد: على جهاز مشغول يبقى حفظ
/// نبضة أو أكثر بعد إيقافه، والاختبار التالي يغلق القاعدة.
class _Usage extends UsageRepository {
  int _open = 0;

  Future<T> _until<T>(Future<T> work) {
    _open++;
    return work.whenComplete(() => _open--);
  }

  @override
  Future<void> add(int childId, int seconds, {DateTime? now}) =>
      _until(super.add(childId, seconds, now: now));

  @override
  Future<int> secondsOn(int childId, DateTime day) =>
      _until(super.secondsOn(childId, day));

  Future<void> finished() async {
    while (_open > 0) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_test').path);
    await AppDatabase.instance.close();
  });

  test('daily limit defaults to 30 and can be changed, 0 = unlimited',
      () async {
    final s = SettingsRepository();
    expect(await s.dailyLimitMinutes(), 30);
    await s.setDailyLimitMinutes(0);
    expect(await s.dailyLimitMinutes(), 0);
  });

  test('usage accumulates per day', () async {
    final u = UsageRepository();
    final d = DateTime(2026, 5, 1);
    await u.add(1, 15, now: d);
    await u.add(1, 15, now: d);
    await u.add(1, 15, now: d.add(const Duration(days: 1)));
    expect(await u.secondsOn(1, d), 30);
    expect(await ChildRepository().totalSecondsUsed(1), 45);
  });

  test('deleting a child removes related data', () async {
    final repo = ChildRepository();
    final id = await repo.add(const ChildDraft(
        nickname: 'ن', avatar: 'star', birthYear: 2018, birthMonth: 1));
    await UsageRepository().add(id, 60);
    await repo.delete(id);
    expect(await repo.byId(id), isNull);
    expect(await repo.totalSecondsUsed(id), 0);
  });

  test('limitReached only when limit > 0 and usage >= limit', () async {
    final c = ProviderContainer(overrides: [
      dailyLimitProvider.overrideWith((_) async => 1),
    ]);
    addTearDown(c.dispose);
    await c.read(dailyLimitProvider.future);
    expect(c.read(limitReachedProvider), isFalse);
    c.read(todaySecondsProvider.notifier).state = 60;
    expect(c.read(limitReachedProvider), isTrue);
  });

  testWidgets('tracker records time for the selected child, not when paused',
      (tester) async {
    await tester.runAsync(() async {
      final id = await ChildRepository().add(const ChildDraft(
          nickname: 'ن', avatar: 'star', birthYear: 2018, birthMonth: 1));
      final usage = _Usage();
      final container = ProviderContainer(
          overrides: [usageRepositoryProvider.overrideWithValue(usage)]);
      container.read(selectedChildIdProvider.notifier).state = id;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const Directionality(
          textDirection: TextDirection.rtl,
          child: UsageTracker(
              tick: Duration(milliseconds: 50),
              secondsPerTick: 1,
              child: SizedBox()),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final counted = await UsageRepository().secondsOn(id, DateTime.now());
      expect(counted, greaterThan(0));
      container.read(usagePauseProvider).hold();
      final before = await UsageRepository().secondsOn(id, DateTime.now());
      await Future<void>.delayed(const Duration(milliseconds: 180));
      expect(await UsageRepository().secondsOn(id, DateTime.now()), before);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await usage.finished();
    });
  });

  testWidgets('the child\'s time stops in the dashboard and goes on after it',
      (t) async {
    await t.runAsync(() async {
      final id = await ChildRepository().add(const ChildDraft(
          nickname: 'ن', avatar: 'star', birthYear: 2018, birthMonth: 1));
      final usage = _Usage();
      final container = ProviderContainer(overrides: [
        childrenProvider.overrideWith((_) async => const []),
        usageRepositoryProvider.overrideWithValue(usage),
      ]);
      addTearDown(container.dispose);
      container.read(selectedChildIdProvider.notifier).state = id;
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: UsageTracker(
          tick: const Duration(milliseconds: 50),
          secondsPerTick: 1,
          child: MaterialApp(
              navigatorKey: nav, home: const ParentDashboardScreen()),
        ),
      ));
      Future<int> after() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return UsageRepository().secondsOn(id, DateTime.now());
      }

      await t.pump();
      final inside = await after();
      expect(await after(), inside, reason: 'وقت ولي الأمر لا يُحسب على الطفل');

      // تُترك اللوحة إلى شاشة تحل محلها (كما في الرجوع إلى الرئيسية).
      unawaited(nav.currentState!.pushAndRemoveUntil(
          PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              pageBuilder: (_, __, ___) => const SizedBox()),
          (_) => false));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(ParentDashboardScreen), findsNothing);
      expect(t.takeException(), isNull);
      expect(await after(), greaterThan(inside));
      await t.pumpWidget(const SizedBox());
      await usage.finished();
    });
  });

  testWidgets('parent turns on the daily reminder and picks an hour',
      (t) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final sched = NoopReminderScheduler();
    await t.pumpWidget(ProviderScope(
      overrides: [
        reminderSchedulerProvider.overrideWithValue(sched),
        childrenProvider.overrideWith((_) async => const []),
      ],
      child: const MaterialApp(home: ParentDashboardScreen()),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await settle();
    // أندرويد 12 وما بعده لا يعد بالدقيقة، فلا نعد بها نحن.
    expect(find.textContaining('قد يؤخّره الهاتف إلى نحو ساعة'), findsOne);
    expect(find.byKey(const Key('reminder_hour_18')), findsNothing);
    await t.tap(find.byKey(const Key('reminder_daily')));
    await settle();
    expect(find.byKey(const Key('reminder_hour_18')), findsOneWidget);
    await t.tap(find.byKey(const Key('reminder_hour_18')));
    await settle();
    final saved =
        await t.runAsync(() => SettingsRepository().reminderSettings());
    expect(saved!.daily, isTrue);
    expect(saved.hour, 18);
    expect(saved.weekly, isFalse);
  });

  testWidgets('a child\'s card says the age and the level of the course',
      (t) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final year = DateTime.now().year;
    await t.pumpWidget(ProviderScope(
      overrides: [
        reminderSchedulerProvider.overrideWithValue(NoopReminderScheduler()),
        childrenProvider.overrideWith((_) async => [
              Child(
                  id: 1,
                  nickname: 'أ',
                  avatar: 'star',
                  birthYear: year - 6,
                  birthMonth: 1,
                  stars: 25),
              Child(
                  id: 2,
                  nickname: 'ب',
                  avatar: 'moon',
                  birthYear: year - 11,
                  birthMonth: 1),
            ]),
      ],
      child: const MaterialApp(home: ParentDashboardScreen()),
    ));
    await t.pump();
    await t.pump(WhenReady.usual);
    // مستواه كما في تقريره وشهاداته، لا رقم من عدد نجومه.
    expect(find.textContaining('العمر 6 سنوات   •   المستوى: أطفال 1   •   '),
        findsOneWidget);
    expect(find.textContaining('العمر 11 سنة   •   المستوى: ناشئة 1   •   '),
        findsOneWidget);
  });

  testWidgets(
      'a child\'s card says what is left to review today, not all of it',
      (t) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      final id = await ChildRepository().add(ChildDraft(
          nickname: 'أ',
          avatar: 'star',
          birthYear: DateTime.now().year - 9,
          birthMonth: 1));
      final long = DateTime.now().subtract(const Duration(days: 60));
      for (var i = 0; i < 30; i++) {
        await ProgressRepository()
            .complete(childId: id, lessonId: 'x$i', stars: 1, now: long);
      }
    });
    await t.pumpWidget(ProviderScope(
      overrides: [
        reminderSchedulerProvider.overrideWithValue(NoopReminderScheduler()),
      ],
      child: const MaterialApp(home: ParentDashboardScreen()),
    ));
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('باقٍ من مراجعة اليوم: 4 دروس'), findsOneWidget);
  });

  testWidgets('deleting a child also deletes their «سمّعني» recordings only',
      (t) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('buraq_rec');
    final store = RecitationStore(baseDir: () async => dir);
    late int gone, kept;
    await t.runAsync(() async {
      final repo = ChildRepository();
      gone = await repo.add(const ChildDraft(
          nickname: 'أ', avatar: 'star', birthYear: 2018, birthMonth: 1));
      kept = await repo.add(const ChildDraft(
          nickname: 'ب', avatar: 'moon', birthYear: 2017, birthMonth: 3));
      for (final id in [gone, kept]) {
        await File(await store.pathFor(id, 1, 1)).writeAsBytes([1, 2, 3]);
        await store.rate(id, 1, 1, 3);
      }
    });
    await t.pumpWidget(ProviderScope(
      overrides: [
        reminderSchedulerProvider.overrideWithValue(NoopReminderScheduler()),
        recitationStoreProvider.overrideWithValue(store),
      ],
      child: const MaterialApp(home: ParentDashboardScreen()),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await settle();
    final del = find.byKey(Key('delete_$gone'));
    await t.ensureVisible(del);
    await t.tap(del);
    await settle();
    // حساب على الهاتف وحده.
    expect(find.textContaining('حساب الأسرة'), findsNothing);
    await t.tap(find.byKey(const Key('confirm_delete')));
    await settle();
    bool exists(int id) =>
        Directory('${dir.path}/recitations/c$id').existsSync();
    expect(exists(gone), isFalse);
    expect(exists(kept), isTrue);
    expect(await t.runAsync(() => store.recorded(kept)), {
      1: {1}
    });
    expect(await t.runAsync(() => store.stars(kept, 1)), {1: 3});
    expect(await t.runAsync(() => ChildRepository().byId(gone)), isNull);
  });
}
