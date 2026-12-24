import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/theme/app_theme.dart';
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

  /// علامة براق البيضاء (`tool/ci/res/drawable`). أيقونة التطبيق لا تصلح هنا:
  /// تظهر مربعًا أبيض، وعلى أندرويد 8.0 تُسقط واجهة الهاتف كلها مرة بعد مرة.
  static const _icon = 'ic_stat_buraq';

  static NotificationDetails _details(String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          'parent_reminders',
          'تذكيرات ولي الأمر',
          channelDescription: 'تذكير بحصة اليوم وملخص الأسبوع',
          color: AppColors.navy,
          // أسماء الأطفال كلهم تُقرأ، لا أول سطر منها.
          styleInformation: BigTextStyleInformation(body),
          // يختفي قبل تذكير الغد، فلا تتكدّس على من لم يفتح التطبيق أيامًا.
          timeoutAfter: const Duration(hours: 20).inMilliseconds,
        ),
      );

  Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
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
    // في الدقيقة نفسها على أندرويد 11 وما قبله: الموعد التقريبي هناك قد يتأخر
    // ساعات. وما بعده يطلب لها إذنًا خاصًا، وتأخيره ساعة على الأكثر.
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        // بالتوقيت العالمي: قائمة التوقيت الصيفي على الهواتف القديمة قديمة أيضًا.
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        notificationDetails: _details(r.body),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

ReminderScheduler defaultReminderScheduler() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? LocalReminderScheduler()
        : NoopReminderScheduler();
