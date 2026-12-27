import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/pin_tries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// رمز ولي الأمر أربعة أرقام: لا يصل إليه الطفل بالتجربة.
void main() {
  var at = DateTime(2026, 12, 27, 9);
  void later(Duration d) => at = at.add(d);

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_test').path);
    PinTries.now = () => at;
    addTearDown(() => PinTries.now = DateTime.now);
    await SettingsRepository().setPin('1234');
  });
  tearDown(AppDatabase.instance.close);

  Future<bool> tries(String pin) => SettingsRepository().verifyPin(pin);
  Future<Duration> wait() => SettingsRepository().pinWait();

  /// يجرّب خمسة رموز خاطئة. ومن يفتح الهاتف كل مرة من جديد كمن لم يغلقه.
  Future<void> five() async {
    for (var i = 0; i < 5; i++) {
      expect(await wait(), Duration.zero, reason: 'بعد $i');
      expect(await tries('000$i'), isFalse);
    }
  }

  test('five wrong ones in a row: a minute, in which none is right', () async {
    await five();
    expect(await wait(), const Duration(minutes: 1));
    expect(await tries('1234'), isFalse);
    later(const Duration(seconds: 59));
    expect(await wait(), const Duration(seconds: 1));
    expect(await tries('1234'), isFalse);
    later(const Duration(seconds: 1));
    expect(await wait(), Duration.zero);
    expect(await tries('1234'), isTrue);
  });

  test('and five minutes after every five more', () async {
    await five();
    for (var i = 0; i < 2; i++) {
      later(const Duration(minutes: 5));
      await five();
      expect(await wait(), const Duration(minutes: 5));
    }
  });

  test('the right one is a new start', () async {
    for (var i = 0; i < 3; i++) {
      for (var n = 0; n < 4; n++) {
        expect(await tries('9999'), isFalse);
      }
      expect(await tries('1234'), isTrue);
    }
    expect(await wait(), Duration.zero);
  });

  test('so is a new one, chosen by who forgot it', () async {
    await five();
    await SettingsRepository().setPin('4321');
    expect(await wait(), Duration.zero);
    expect(await tries('4321'), isTrue);
  });

  test('a phone whose clock went back keeps nobody out', () async {
    await five();
    later(const Duration(days: -400));
    expect(await wait(), Duration.zero);
    expect(await tries('1234'), isTrue);
  });
}
