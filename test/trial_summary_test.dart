import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/trial_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

CourseSession _s(int n, List<String> l) =>
    CourseSession(n: n, unit: 1, unitTitle: 'و', lessons: l);

void main() {
  final now = DateTime(2027, 2, 7, 18);

  test('summary computes the plan metrics', () {
    final courses = [
      for (var n = 1; n <= 10; n++) _s(n, ['l${n}a', 'l${n}b']),
      _s(19, ['x19a', 'x19b']),
    ];
    final done = <String, DateTime?>{
      for (var n = 1; n <= 9; n++) ...{
        'l${n}a': DateTime(2027, 1, 1 + n),
        'l${n}b': DateTime(2027, 1, 1 + n),
      },
      'x19a': DateTime(2027, 2, 6),
      'x19b': DateTime(2027, 2, 6),
      'extra': null,
    };
    final usage = [
      for (var i = 29; i >= 0; i--)
        (DateTime(2027, 2, 7).subtract(Duration(days: i)), i < 3 ? 600 : 0),
    ];
    final s = computeTrialSummary(
      level: CourseLevel.values.first,
      done: done,
      mistakes: {'l9b': 0, 'x19b': 3},
      usage: usage,
      courses: courses,
      now: now,
    );
    expect(s.sessionsDone, 10);
    expect(s.sessions7, 1);
    expect(s.unitChecks, 2);
    expect(s.unitChecksPassed, 1);
    expect(s.activeDays7, 3);
    expect(s.activeDays30, 3);
    expect(s.minutes7, 30);
    expect(s.daysSinceStart, 36); // من 2 يناير
    expect(s.returnedAfterMonth, isTrue);
    final text = s.toText();
    expect(text, contains('1 من 2'));
    expect(RegExp('[٠-٩]').hasMatch(text), isFalse);
  });

  test('a new child has no start day and did not return', () {
    final s = computeTrialSummary(
        level: CourseLevel.values.first,
        done: const {},
        mistakes: const {},
        usage: const [],
        courses: const [],
        now: now);
    expect(s.daysSinceStart, isNull);
    expect(s.returnedAfterMonth, isFalse);
  });

  group('database', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('v7 upgrades to v8 and mistakes are kept from the first try only',
        () async {
      final dir = Directory.systemTemp.createTempSync('buraq_v8').path;
      await databaseFactory.setDatabasesPath(dir);
      await AppDatabase.instance.close();
      final old = await databaseFactory.openDatabase(p.join(dir, 'buraq.db'),
          options: OpenDatabaseOptions(
            version: 7,
            onCreate: (db, _) async {
              await db.execute('''CREATE TABLE progress(
                id INTEGER PRIMARY KEY AUTOINCREMENT, child_id INTEGER NOT NULL,
                lesson_id TEXT NOT NULL, status TEXT NOT NULL, score INTEGER,
                completed_at TEXT, UNIQUE(child_id, lesson_id))''');
              await db.insert('progress', {
                'child_id': 1,
                'lesson_id': 'old',
                'status': 'done',
              });
            },
          ));
      await old.close();
      final db = await AppDatabase.instance.database;
      final cols = await db.rawQuery('PRAGMA table_info(progress)');
      expect(cols.map((c) => c['name']), contains('mistakes'));

      await AppDatabase.instance.close();
      await databaseFactory.deleteDatabase(p.join(dir, 'buraq.db'));
      const id = 1;
      final repo = ProgressRepository();
      await repo.complete(
          childId: id, lessonId: 'a', stars: 3, mistakes: 1, now: now);
      await repo.complete(
          childId: id, lessonId: 'a', stars: 3, mistakes: 0, now: now);
      expect((await repo.mistakes(id))['a'], 1);
    });
  });
}
