import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// التطبيق يستعمل SQLite الذي في الهاتف نفسه: 3.9 على أندرويد 7، و3.22 على
/// أندرويد 9 و10. أما الاختبارات فتعمل بنسخة حديثة، فلا تكشف جملة لا يعرفها
/// هاتف قديم. لذلك تُفحص الجمل نفسها هنا.
const _tooNew = {
  'UPSERT (3.24)': r'ON\s+CONFLICT\s*(\([^)]*\))?\s*DO\b',
  'RETURNING (3.35)': r'\bRETURNING\b',
  'window functions (3.25)': r'\bOVER\s*\(',
  'RENAME or DROP COLUMN (3.25, 3.35)': r'\b(RENAME|DROP)\s+COLUMN\b',
  'aggregate FILTER (3.30)': r'\bFILTER\s*\(\s*WHERE\b',
  'NULLS FIRST or LAST (3.30)': r'\bNULLS\s+(FIRST|LAST)\b',
  'IIF (3.32)': r'\bIIF\s*\(',
  'STRICT tables (3.37)': r'\)\s*STRICT\b',
  'generated columns (3.31)': r'\bGENERATED\s+ALWAYS\b',
};

void main() {
  test('no SQL that the SQLite of Android 7 to 10 does not know', () {
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f
          .readAsStringSync()
          .replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '')
          // الجمل الطويلة مقسومة على أسطر: تُوصل قبل الفحص.
          .replaceAll(RegExp(r"'\s*\n\s*'"), '');
      for (final MapEntry(key: what, value: sql) in _tooNew.entries) {
        if (RegExp(sql).hasMatch(src)) found.add('${f.path}: $what');
      }
    }
    expect(found, isEmpty);
  });

  test('time of use adds up through the day, and each day on its own',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_usage').path);
    final usage = UsageRepository();
    final today = DateTime(2026, 12, 24, 10);
    // نبضتان في اللحظة نفسها لا تضيع إحداهما.
    await Future.wait([
      usage.add(1, 15, now: today),
      usage.add(1, 15, now: today),
    ]);
    await usage.add(1, 15, now: today.add(const Duration(hours: 2)));
    await usage.add(2, 15, now: today);
    await usage.add(1, 15, now: today.add(const Duration(days: 1)));
    expect(await usage.secondsOn(1, today), 45);
    expect(await usage.secondsOn(2, today), 15);
    expect(await usage.secondsOn(1, today.add(const Duration(days: 1))), 15);
  });
}
