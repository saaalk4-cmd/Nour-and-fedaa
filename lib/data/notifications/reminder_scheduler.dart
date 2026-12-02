import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/reminders.dart';

/// يضع تذكيرات ولي الأمر على الجهاز.
abstract class ReminderScheduler {
  /// يطلب إذن الإشعارات (Android 13+). true = مسموح.
  Future<bool> requestPermission();

  /// يلغي كل تذكيرات براق ثم يجدول هذه.
  Future<void> replaceAll(List<PlannedReminder> reminders);
}

/// للاختبارات وللمنصات بلا إشعارات (الويب).
class NoopReminderScheduler implements ReminderScheduler {
  final scheduled = <PlannedReminder>[];

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async {
    scheduled
      ..clear()
      ..addAll(reminders);
  }
}

class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'parent_reminders',
      'تذكيرات ولي الأمر',
      channelDescription: 'تذكير بحصة اليوم وملخص الأسبوع',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // منطقة غير معروفة: نبقى على UTC، والوقت يُحوَّل من التوقيت المحلي للجهاز.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> requestPermission() async {
    await _init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async {
    await _init();
    for (final id in allReminderIds) {
      await _plugin.cancel(id: id);
    }
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        scheduledDate: tz.TZDateTime.from(r.at, tz.local),
        notificationDetails: _details,
        // بلا منبّه دقيق: لا نحتاج إذن SCHEDULE_EXACT_ALARM، ودقائق تأخير لا تضر.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

ReminderScheduler defaultReminderScheduler() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? LocalReminderScheduler()
        : NoopReminderScheduler();
