import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// ما يضبطه flutter_test_config.dart لكل الاختبارات.
void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('a screen may close while the database is busy', (t) async {
    final free = Completer<void>();
    final db = await t.runAsync(() async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      final busy = Completer<void>();
      unawaited(db.transaction((_) {
        busy.complete();
        return free.future;
      }));
      await busy.future;
      return db;
    });
    addTearDown(free.complete);
    // شاشة سألت القاعدة وأُغلقت والجواب في الطريق: لا مؤقت يبقى بعدها.
    unawaited(db!.query('sqlite_master'));
  });
}
