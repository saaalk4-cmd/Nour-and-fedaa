import 'package:sqflite/sqflite.dart';

import '../../domain/spaced_review.dart';
import '../db/app_database.dart';
import 'usage_repository.dart' show dayKey;

class ReviewRepository {
  /// معرّفات الدروس المستحقة للمراجعة اليوم أو قبله، الأقدم أولًا.
  Future<List<String>> due(int childId, {DateTime? now}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'review',
      columns: ['lesson_id'],
      where: 'child_id = ? AND due_day <= ?',
      whereArgs: [childId, dayKey(now ?? DateTime.now())],
      orderBy: 'due_day ASC, lesson_id ASC',
    );
    return rows.map((r) => r['lesson_id']! as String).toList();
  }

  /// ما بقي من مراجعة اليوم: [limit] في اليوم على الأكثر، بلا [skip] (ما أوقفه
  /// فريق براق). [surahOf]: سورة الدرس إن كان درس حفظ.
  Future<List<String>> today(int childId,
      {required int limit,
      Set<String> skip = const {},
      int? Function(String lesson)? surahOf,
      DateTime? now}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
        'SELECT r.lesson_id, r.box, r.due_day, p.completed_at FROM review r '
        'LEFT JOIN progress p '
        'ON p.child_id = r.child_id AND p.lesson_id = r.lesson_id '
        'WHERE r.child_id = ? ORDER BY r.due_day, r.lesson_id',
        [childId]);
    return reviewsLeft([
      for (final r in rows)
        if (!skip.contains(r['lesson_id']))
          (
            id: r['lesson_id']! as String,
            box: r['box']! as int,
            due: DateTime.parse(r['due_day']! as String),
            learned: DateTime.tryParse((r['completed_at'] as String?) ?? ''),
            surah: surahOf?.call(r['lesson_id']! as String),
          )
    ], now ?? DateTime.now(), limit);
  }

  /// يسجّل نتيجة مراجعة درس ويحدّد موعد المرة التالية.
  /// لفئة البراعم لا يُحكم على الطفل: تُحسب كل مراجعة منجزة ناجحة.
  Future<void> recordReview(
    int childId,
    String lessonId, {
    required bool remembered,
    DateTime? now,
  }) async =>
      _record(await AppDatabase.instance.database, childId, lessonId,
          remembered, now ?? DateTime.now());

  /// راجع الطفل سورة كاملة بلعبتها: يُسجَّل ما استحق من [lessons]، دروس السورة،
  /// وما لم يحن موعده يبقى على موعده.
  Future<void> recordDue(int childId, Iterable<String> lessons,
      {required bool remembered, DateTime? now}) async {
    final today = now ?? DateTime.now();
    final waiting = (await due(childId, now: today)).toSet();
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      for (final l in lessons.where(waiting.contains)) {
        await _record(txn, childId, l, remembered, today);
      }
    });
  }

  static Future<void> _record(DatabaseExecutor db, int childId, String lessonId,
      bool remembered, DateTime today) async {
    final rows = await db.query('review',
        where: 'child_id = ? AND lesson_id = ?',
        whereArgs: [childId, lessonId]);
    if (rows.isEmpty) return;
    final box = nextBox(rows.first['box']! as int, remembered: remembered);
    await db.update(
      'review',
      {'box': box, 'due_day': dayKey(dueDateFor(box, today))},
      where: 'child_id = ? AND lesson_id = ?',
      whereArgs: [childId, lessonId],
    );
  }

  /// يضيف الدرس لجدول المراجعة (الصندوق الأول) إن لم يكن فيه.
  static Future<void> scheduleInTxn(
    DatabaseExecutor txn,
    int childId,
    String lessonId,
    DateTime now,
  ) =>
      txn.insert(
        'review',
        {
          'child_id': childId,
          'lesson_id': lessonId,
          'box': 0,
          'due_day': dayKey(dueDateFor(0, now)),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
}
