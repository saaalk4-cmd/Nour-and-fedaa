import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_delete').path);
  });

  test('deleting a child clears only that child\'s saved things', () async {
    final children = ChildRepository();
    final settings = SettingsRepository();
    final a = await children.add(const ChildDraft(
        nickname: 'أ', avatar: 'star', birthYear: 2019, birthMonth: 1));
    final b = await children.add(const ChildDraft(
        nickname: 'ب', avatar: 'moon', birthYear: 2017, birthMonth: 3));
    // رقم يبدأ برقم الطفل الأول (مثل 1 و12) يجب ألا يتأثر.
    final lookalike = int.parse('$a$b');
    List<String> keysOf(int id) => [
          'goal_$id',
          'tadabbur_$id',
          'qaida_$id',
          'garden_$id',
          'coloring_$id',
          'trace_$id',
          'memory_$id',
          'balloons_$id',
          'words_$id',
          'sentences_$id',
          'wordsearch_$id',
          'stories_$id',
          'prayers_$id',
          'occasions_$id',
          'band_seen_$id',
          'hifz_$id',
          'ask_$id',
          'halfway_$id',
          'ramadan_log_${id}_2026',
        ];
    for (final id in [a, b, lookalike]) {
      for (final k in keysOf(id)) {
        await settings.write(k, 'x');
      }
    }
    await settings.write('pin_hash', 'keep');

    await children.delete(a);

    for (final k in keysOf(a)) {
      expect(await settings.read(k), isNull, reason: k);
    }
    for (final k in [...keysOf(b), ...keysOf(lookalike)]) {
      expect(await settings.read(k), 'x', reason: k);
    }
    expect(await settings.read('pin_hash'), 'keep');
    expect([for (final c in await children.all()) c.id], [b]);
  });
}
