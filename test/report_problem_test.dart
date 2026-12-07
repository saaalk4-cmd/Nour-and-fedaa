import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/repositories/report_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FlakyStore extends MemoryCloudStore {
  bool fail = true;
  @override
  Future<void> addReport(String uid, Map<String, dynamic> data) async {
    if (fail) throw Exception('offline');
    return super.addReport(uid, data);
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
        Directory.systemTemp.createTempSync('buraq_rep').path);
    await AppDatabase.instance.close();
  });

  test('reports wait on the phone until they can be sent', () async {
    final repo = ReportRepository();
    await repo.add(
        lessonId: 'a_akhlaq_truth',
        lessonTitle: 'الصدق',
        kind: 'answer',
        note: '  الخيار الثاني أيضًا صحيح ',
        now: DateTime(2026, 12, 2));
    expect((await repo.pending()).single['note'], 'الخيار الثاني أيضًا صحيح');

    final store = _FlakyStore();
    expect(await repo.flush(store, 'u1'), 0);
    expect((await repo.pending()).length, 1); // لم يضع

    store.fail = false;
    expect(await repo.flush(store, 'u1'), 1);
    expect(await repo.pending(), isEmpty);
    expect(store.reports['u1']!.single['lessonId'], 'a_akhlaq_truth');
    expect(store.reports['u1']!.single['kind'], 'answer');
  });

  test('deleting the account removes the reports too', () async {
    final store = MemoryCloudStore();
    await store.addReport('u1', {'lessonId': 'x'});
    await store.deleteAll('u1');
    expect(store.reports['u1'], isNull);
  });
}
