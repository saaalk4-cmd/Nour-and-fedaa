import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/trial_summary.dart';
import 'package:buraq/features/parent/trial_summary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/fake_pin.dart';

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
    // من أي نسخة جاءت الأرقام، إن عرفها الهاتف.
    expect(text, isNot(contains('الإصدار')));
    expect(s.toText(version: '0.1.455'), contains('الإصدار: 0.1.455'));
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

  testWidgets('what the parent sends says which version it came from',
      (t) async {
    const phone = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = t.binding.defaultBinaryMessenger;
    String? sent;
    final pinned = FakeScreenPin();
    messenger.setMockMethodCallHandler(phone, (call) async {
      sent = (call.arguments as Map)['text'] as String?;
      return '';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(phone, null));
    final summary = computeTrialSummary(
        level: CourseLevel.values.first,
        done: const {},
        mistakes: const {},
        usage: const [],
        courses: const [],
        now: now);
    await t.pumpWidget(ProviderScope(
      overrides: [
        trialSummaryProvider(1).overrideWith((_) async => summary),
        appVersionProvider.overrideWith((_) async => '0.1.455'),
        screenPinProvider.overrideWithValue(pinned),
      ],
      child: const MaterialApp(
          home: Scaffold(body: TrialSummaryButton(childId: 1))),
    ));
    await t.tap(find.byKey(const Key('trial_summary_share')));
    await t.pump();
    expect(sent, summary.toText(version: '0.1.455'));

    // والهاتف مع الطفل لا يفتح تطبيقًا آخر، فيُقال له لماذا.
    sent = null;
    pinned.alone = true;
    await t.tap(find.byKey(const Key('trial_summary_share')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(sent, isNull);
    expect(find.text('استعِد الهاتف من طفلك أولًا، من لوحة ولي الأمر'),
        findsOneWidget);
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
              await db.execute('''CREATE TABLE children(
                id INTEGER PRIMARY KEY AUTOINCREMENT, nickname TEXT NOT NULL,
                avatar TEXT NOT NULL DEFAULT 'star', birth_year INTEGER NOT NULL,
                birth_month INTEGER NOT NULL, band_override TEXT,
                course_level TEXT, cloud_id TEXT,
                stars INTEGER NOT NULL DEFAULT 0, points INTEGER NOT NULL DEFAULT 0)''');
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
