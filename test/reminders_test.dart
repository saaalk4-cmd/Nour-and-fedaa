import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/notifications/reminder_scheduler.dart';
import 'package:buraq/data/notifications/reminder_service.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/reminders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  // الأربعاء 2 ديسمبر 2026، الثالثة عصرًا
  final now = DateTime(2026, 12, 2, 15);
  const kid = ChildReminderInfo(
      nickname: 'يوسف', sessionNumber: 14, unitTitle: 'صلاتي نوري');

  group('plan', () {
    test('everything off by default: no notifications', () {
      expect(planReminders(const ReminderSettings(), [kid], now), isEmpty);
    });

    test('daily: seven days ahead at the chosen hour, today included', () {
      final p = planReminders(
          const ReminderSettings(daily: true, hour: 17), [kid], now);
      expect(p.length, 7);
      expect(p.first.at, DateTime(2026, 12, 2, 17));
      expect(p.last.at, DateTime(2026, 12, 8, 17));
      expect(p.map((r) => r.id).toSet().length, 7);
      expect(
          p.first.body, 'يوسف: الحصة 14 • صلاتي نوري. حصة اليوم دقائق قليلة.');
    });

    test('no reminder today once every child has done a lesson', () {
      const done = ChildReminderInfo(
          nickname: 'يوسف', sessionNumber: 14, doneToday: true);
      final p = planReminders(
          const ReminderSettings(daily: true, hour: 17), [done], now);
      expect(p.first.at, DateTime(2026, 12, 3, 17));
      expect(p.length, 6);
    });

    test('a passed hour today is skipped', () {
      final p = planReminders(
          const ReminderSettings(daily: true, hour: 10), [kid], now);
      expect(p.first.at, DateTime(2026, 12, 3, 10));
    });

    test('weekly summary lands on the next Friday at 10, without blame', () {
      final p = planReminders(const ReminderSettings(weekly: true), [kid], now);
      expect(p.single.id, weeklyReminderId);
      expect(p.single.at, DateTime(2026, 12, 4, 10));
      expect(p.single.at.weekday, DateTime.friday);
      expect(p.single.body, 'أسبوع جديد يبدأ، وحصة واحدة تكفي للبداية.');
    });

    test('weekly body counts sessions per child', () {
      expect(
          weeklyBody(const [
            ChildReminderInfo(nickname: 'يوسف', sessionsThisWeek: 3),
            ChildReminderInfo(nickname: 'مريم', sessionsThisWeek: 1),
            ChildReminderInfo(nickname: 'علي'),
          ]),
          'حصص هذا الأسبوع: يوسف 3، مريم 1. افتح التقرير لترى التفاصيل.');
    });

    test('a daily line speaks of a boy and a girl alike', () {
      expect(dailyBody(const [ChildReminderInfo(nickname: 'مريم')]),
          'مريم: درس قصير في الانتظار. حصة اليوم دقائق قليلة.');
    });

    test('no children: nothing to remind about', () {
      expect(
          planReminders(const ReminderSettings(daily: true), [], now), isEmpty);
    });
  });

  group('service', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() async {
      await databaseFactory.setDatabasesPath(
          Directory.systemTemp.createTempSync('buraq_rem').path);
      await AppDatabase.instance.close();
    });

    test('reads children and progress, and schedules from saved settings',
        () async {
      final id = await ChildRepository().add(const ChildDraft(
          nickname: 'يوسف', avatar: 'star', birthYear: 2017, birthMonth: 1));
      await SettingsRepository().setReminderSettings(
          const ReminderSettings(daily: true, hour: 18, weekly: true));
      final sched = NoopReminderScheduler();
      final service = ReminderService(
        scheduler: sched,
        settings: SettingsRepository(),
        children: ChildRepository(),
        progress: ProgressRepository(),
        sessions: SessionRepository(),
      );
      var plan = await service.refresh(now: now);
      expect(plan.length, 8); // 7 أيام + الجمعة
      expect(sched.scheduled.first.body, contains('يوسف: الحصة 1 •'));

      // أتمّ درسًا اليوم: يسقط تذكير اليوم
      await ProgressRepository()
          .complete(childId: id, lessonId: 'x', stars: 1, now: now);
      plan = await service.refresh(now: now);
      expect(plan.where((r) => r.at.day == 2), isEmpty);
    });
  });
}
