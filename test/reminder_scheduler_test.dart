import 'dart:io';

import 'package:buraq/data/notifications/reminder_scheduler.dart';
import 'package:buraq/domain/reminders.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// ما يصل إلى أندرويد نفسه من تذكيرات ولي الأمر.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  late List<MethodCall> calls;
  late bool exactAllowed;

  Iterable<Map<Object?, Object?>> sent(String method) => calls
      .where((c) => c.method == method)
      .map((c) => c.arguments as Map<Object?, Object?>);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = [];
    exactAllowed = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'canScheduleExactNotifications' => exactAllowed,
        'initialize' => true,
        _ => null,
      };
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  final tomorrow = DateTime.now().add(const Duration(days: 1));
  final at = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 17);
  Future<Map<Object?, Object?>> remind() async {
    await LocalReminderScheduler().replaceAll([
      PlannedReminder(
          id: 100, at: at, title: 'وقت براق 🌙', body: 'نجمة: الحصة 1 • نوري')
    ]);
    return sent('zonedSchedule').single;
  }

  test('the icon is the white mark drawn for it, kept in the release build',
      () async {
    await remind();
    final icon = sent('initialize').single['defaultIcon'];
    final mark = File('tool/ci/res/drawable/$icon.xml');
    expect(mark.existsSync(), isTrue, reason: 'لا رسمة باسم $icon');
    // أبيض على شفاف: أندرويد يلوّن كل ما ليس شفافًا بلون واحد.
    expect(
        RegExp('fillColor="([^"]*)"')
            .allMatches(mark.readAsStringSync())
            .map((m) => m[1])
            .toSet(),
        {'#FFFFFFFF'});
    expect(File('tool/ci/res/raw/keep.xml').readAsStringSync(),
        contains('@drawable/$icon'));
  });

  test('it comes at the very minute wherever Android allows that', () async {
    exactAllowed = true;
    final r = await remind();
    expect((r['platformSpecifics']! as Map)['scheduleMode'],
        AndroidScheduleMode.exactAllowWhileIdle.name);
  });

  test('and close to it where Android does not', () async {
    final r = await remind();
    expect((r['platformSpecifics']! as Map)['scheduleMode'],
        AndroidScheduleMode.inexactAllowWhileIdle.name);
  });

  test("the time does not depend on the phone's old list of summer times",
      () async {
    final r = await remind();
    expect(r['timeZoneName'], 'Etc/UTC');
    expect(DateTime.parse('${r['scheduledDateTime']}Z'), at.toUtc());
  });

  test("the whole text can be read, and yesterday's reminder goes by itself",
      () async {
    final p = (await remind())['platformSpecifics']! as Map;
    expect((p['styleInformation'] as Map)['bigText'], 'نجمة: الحصة 1 • نوري');
    expect(p['timeoutAfter'], lessThan(24 * 60 * 60 * 1000));
  });

  test('plans replaced: every earlier one is cancelled first', () async {
    await remind();
    expect(sent('cancel').map((a) => a['id']), allReminderIds);
    expect(calls.indexWhere((c) => c.method == 'zonedSchedule'),
        greaterThan(calls.lastIndexWhere((c) => c.method == 'cancel')));
  });
}
