import 'package:sqflite/sqflite.dart';

import '../../domain/friday.dart';
import '../../domain/streak.dart';
import '../../domain/badges.dart';
import '../../domain/course_session.dart';
import '../db/app_database.dart';

class BadgeRepository {
  Future<List<String>> earned(int childId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('badges',
        columns: ['badge_id'],
        where: 'child_id = ?',
        whereArgs: [childId],
        orderBy: 'earned_at ASC');
    // الجدول نفسه يحمل أختام الحفظ (HifzRepository)، وليست من شارات الدروس.
    return [
      for (final r in rows)
        if (r['badge_id']! as String case final id when badgeById(id) != null)
          id,
    ];
  }

  /// يمنح كل شارة استُحقت ولم تُمنح بعد، ويعيد الجديد منها فقط.
  /// [course]: منهج سنة فئة الطفل، لشارات الحصص والوحدات.
  Future<List<BadgeDef>> evaluate(int childId,
      {DateTime? now, List<CourseSession> course = const []}) async {
    final db = await AppDatabase.instance.database;
    final lessons = Sqflite.firstIntValue(await db.rawQuery(
            "SELECT COUNT(*) FROM progress WHERE child_id = ? AND status = 'done'",
            [childId])) ??
        0;
    final stars = Sqflite.firstIntValue(await db
            .rawQuery('SELECT stars FROM children WHERE id = ?', [childId])) ??
        0;
    var sessions = 0, units = 0;
    if (course.isNotEmpty) {
      final rows = await db.query('progress',
          columns: ['lesson_id'],
          where: "child_id = ? AND status = 'done'",
          whereArgs: [childId]);
      final done = {for (final r in rows) r['lesson_id']! as String};
      final c = courseStats(course, done);
      sessions = c.sessions;
      units = c.units;
    }
    final today = now ?? FridayChallenge.now();
    var friday = 0;
    if (FridayChallenge.isFriday(today)) {
      final rows = await db.query('progress',
          columns: ['completed_at'],
          where:
              "child_id = ? AND status = 'done' AND completed_at IS NOT NULL",
          whereArgs: [childId]);
      friday = lessonsOn([
        for (final r in rows)
          if (DateTime.tryParse(r['completed_at']! as String) case final d?) d
      ], today);
    }
    final stats = BadgeStats(
      lessonsDone: lessons,
      stars: stars,
      sessionsDone: sessions,
      unitsDone: units,
      courseTotal: course.length,
      fridayLessons: friday,
    );
    final have = (await earned(childId)).toSet();
    final fresh = <BadgeDef>[];
    for (final b in badgeDefs) {
      if (have.contains(b.id) || !b.earnedBy(stats)) continue;
      await AppDatabase.instance.save((db) => db.insert(
            'badges',
            {
              'child_id': childId,
              'badge_id': b.id,
              'earned_at': (now ?? DateTime.now()).toIso8601String(),
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          ));
      fresh.add(b);
    }
    return fresh;
  }
}
