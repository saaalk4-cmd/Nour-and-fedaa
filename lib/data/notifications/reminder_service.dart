import '../../domain/course_session.dart';
import '../../domain/reminders.dart';
import '../../domain/streak.dart';
import '../repositories/child_repository.dart';
import '../repositories/progress_repository.dart';
import '../repositories/session_repository.dart';
import '../repositories/settings_repository.dart';
import 'reminder_scheduler.dart';

/// يجمع حال كل طفل ويعيد جدولة تذكيرات ولي الأمر.
/// يُستدعى عند فتح التطبيق، وبعد كل درس، وعند تغيير الإعدادات.
class ReminderService {
  ReminderService({
    required this.scheduler,
    required this.settings,
    required this.children,
    required this.progress,
    required this.sessions,
  });

  final ReminderScheduler scheduler;
  final SettingsRepository settings;
  final ChildRepository children;
  final ProgressRepository progress;
  final SessionRepository sessions;

  Future<List<ChildReminderInfo>> childInfos(DateTime now) async {
    final out = <ChildReminderInfo>[];
    for (final c in await children.all()) {
      final done = await progress.completed(c.id);
      final at = <String, DateTime>{
        for (final (id, t) in done)
          if (t != null) id: t,
      };
      final doneIds = {for (final (id, _) in done) id};
      final course = await sessions.forBand(c.band());
      final today = pickTodaySession(course, doneIds);
      final weekAgo = now.subtract(const Duration(days: 7));
      final thisWeek = course.where((s) {
        if (!s.isDone(doneIds)) return false;
        final last = s.lessons
            .map((l) => at[l])
            .whereType<DateTime>()
            .fold<DateTime?>(null, (m, t) => m == null || t.isAfter(m) ? t : m);
        return last != null && last.isAfter(weekAgo);
      }).length;
      final finishedCourse =
          course.isNotEmpty && course.every((s) => s.isDone(doneIds));
      out.add(ChildReminderInfo(
        nickname: c.nickname,
        sessionNumber: finishedCourse ? null : today?.n,
        unitTitle: finishedCourse ? null : today?.unitTitle,
        doneToday: lessonsOn(at.values, now) > 0,
        sessionsThisWeek: thisWeek,
      ));
    }
    return out;
  }

  Future<List<PlannedReminder>> refresh({DateTime? now}) async {
    final t = now ?? DateTime.now();
    final plan =
        planReminders(await settings.reminderSettings(), await childInfos(t), t);
    try {
      await scheduler.replaceAll(plan);
    } catch (_) {
      // فشل الجدولة لا يوقف التطبيق: يُعاد المحاولة عند الفتح التالي.
    }
    return plan;
  }
}
