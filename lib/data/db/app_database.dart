import 'dart:async';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../sync/cloud_id.dart';

export 'package:sqflite/sqflite.dart' show DatabaseException;

/// قاعدة البيانات المحلية (تعمل بدون إنترنت).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    return _db ??= await _open();
  }

  /// كم مرة لم يُحفظ ما فعله الطفل أو ولي أمره، وهاتف امتلأت ذاكرته هو السبب
  /// غالبًا. يقوله لهما `SaveNotice`.
  final notSaved = ValueNotifier(0);

  /// كل ما يُحفظ يمر من هنا، فلا يضيع شيء بلا خبر. ومن طلب الحفظ يصله الخطأ أيضًا.
  Future<T> save<T>(Future<T> Function(Database db) write) async {
    try {
      return await write(await database);
    } on DatabaseException {
      if (Zone.current[_quiet] == null) notSaved.value++;
      rethrow;
    }
  }

  /// ما يُحفظ في [work] لم يطلبه أحد، كعدّ الوقت: لا خبر عنه إن لم يُحفظ.
  static Future<T> quietly<T>(Future<T> Function() work) =>
      runZoned(work, zoneValues: {_quiet: true});

  static const _quiet = #quietly;

  /// يمسح كل البيانات المحلية (عند حذف الحساب).
  Future<void> wipe() async {
    try {
      await (await database).transaction((txn) async {
        for (final t in [
          'review',
          'placement',
          'usage_log',
          'badges',
          'progress',
          'children',
          'settings',
        ]) {
          await txn.delete(t);
        }
      });
    } on DatabaseException {
      // الحذف نفسه يحتاج إلى مكان لا يجده في هاتف ممتلئ، وحذف الملف كله لا يحتاج.
      await close();
      await deleteDatabase(await _path);
    }
  }

  /// يغلق الاتصال (للاختبارات).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  static Future<String> get _path async =>
      p.join(await getDatabasesPath(), 'buraq.db');

  Future<Database> _open() async => openDatabase(
        await _path,
        version: 9,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );

  Future<void> _onCreate(Database db, int version) async {
    await _createChildren(db);
    await db.execute('''
      CREATE TABLE progress(
        child_id INTEGER NOT NULL,
        lesson_id TEXT NOT NULL,
        status TEXT NOT NULL,
        score INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT,
        mistakes INTEGER,
        PRIMARY KEY(child_id, lesson_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE badges(
        child_id INTEGER NOT NULL,
        badge_id TEXT NOT NULL,
        earned_at TEXT NOT NULL,
        PRIMARY KEY(child_id, badge_id)
      )
    ''');
    await _createPlacement(db);
    await _createReview(db);
    await _createQuranCache(db);
    await db.execute('''
      CREATE TABLE settings(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE usage_log(
        child_id INTEGER NOT NULL,
        day TEXT NOT NULL,
        seconds INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(child_id, day)
      )
    ''');
  }

  Future<void> _createPlacement(Database db) async {
    await db.execute('''
      CREATE TABLE placement(
        child_id INTEGER NOT NULL,
        track TEXT NOT NULL,
        level INTEGER NOT NULL,
        PRIMARY KEY(child_id, track)
      )
    ''');
  }

  Future<void> _createQuranCache(Database db) async {
    await db.execute('''
      CREATE TABLE quran_cache(
        surah INTEGER PRIMARY KEY,
        payload TEXT NOT NULL,
        fetched_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createReview(Database db) async {
    await db.execute('''
      CREATE TABLE review(
        child_id INTEGER NOT NULL,
        lesson_id TEXT NOT NULL,
        box INTEGER NOT NULL DEFAULT 0,
        due_day TEXT NOT NULL,
        PRIMARY KEY(child_id, lesson_id)
      )
    ''');
  }

  Future<void> _createChildren(Database db) async {
    await db.execute('''
      CREATE TABLE children(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nickname TEXT NOT NULL,
        avatar TEXT NOT NULL DEFAULT 'star',
        birth_year INTEGER NOT NULL,
        birth_month INTEGER NOT NULL,
        band_override TEXT,
        course_level TEXT,
        chosen_at TEXT,
        cloud_id TEXT,
        stars INTEGER NOT NULL DEFAULT 0,
        points INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  /// v2: ملفات الأطفال بلقب وشهر/سنة ميلاد (بدل الاسم والعمر).
  /// التطبيق لم يُنشر بعد، فنعيد إنشاء الجدول بلا ترحيل.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('DROP TABLE IF EXISTS children');
      await _createChildren(db);
    }
    if (oldVersion < 3) {
      await _createPlacement(db);
    }
    if (oldVersion < 4) {
      await _createReview(db);
    }
    if (oldVersion < 5) {
      // v5: معرّف سحابي ثابت لكل طفل للمزامنة بين الأجهزة.
      final cols = await db.rawQuery('PRAGMA table_info(children)');
      if (!cols.any((c) => c['name'] == 'cloud_id')) {
        await db.execute('ALTER TABLE children ADD COLUMN cloud_id TEXT');
      }
      final rows = await db.query('children',
          columns: ['id'], where: 'cloud_id IS NULL');
      for (final r in rows) {
        await db.update('children', {'cloud_id': newCloudId()},
            where: 'id = ?', whereArgs: [r['id']]);
      }
    }
    if (oldVersion < 6) {
      await _createQuranCache(db);
    }
    if (oldVersion < 7 && oldVersion >= 2) {
      // v7: المستوى اللي وصله الطفل في المنهج.
      await db.execute('ALTER TABLE children ADD COLUMN course_level TEXT');
    }
    if (oldVersion < 8) {
      // v8: عدد الأخطاء في أول مرة يخلّص فيها الطفل الدرس (لمقياس «من أول مرة»).
      final cols = await db.rawQuery('PRAGMA table_info(progress)');
      if (cols.isNotEmpty && !cols.any((c) => c['name'] == 'mistakes')) {
        await db.execute('ALTER TABLE progress ADD COLUMN mistakes INTEGER');
      }
    }
    if (oldVersion < 9 && oldVersion >= 2) {
      // v9: متى اختيرت للطفل فئته ومستواه، فيغلب الأحدث بين هاتفين.
      await db.execute('ALTER TABLE children ADD COLUMN chosen_at TEXT');
    }
  }
}
