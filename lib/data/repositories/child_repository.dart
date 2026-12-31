import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../sync/cloud_id.dart';
import '../models/child.dart';
import '../../domain/age_band.dart';
import '../../domain/course_level.dart';

class ChildRepository {
  Future<List<Child>> all() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('children', orderBy: 'birth_year ASC, id ASC');
    return rows.map(Child.fromMap).toList();
  }

  Future<Child?> byId(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('children', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Child.fromMap(rows.first);
  }

  /// يحفظ طفلًا جديدًا ويعيد معرّفه.
  Future<int> add(ChildDraft draft, {AgeBand? bandOverride}) {
    assert(draft.isComplete);
    return AppDatabase.instance.save((db) => db.insert('children', {
          'nickname': draft.nickname.trim(),
          'avatar': draft.avatar,
          'birth_year': draft.birthYear,
          'birth_month': draft.birthMonth,
          'band_override': bandOverride?.name,
          'chosen_at': chosenNow(),
          'cloud_id': newCloudId(),
        }));
  }

  /// تغيير الفئة يدويًا يرجّع الطفل لأول مستوى فيها، إلا إن حُدّد [level].
  Future<void> setBand(int id, AgeBand? band, {CourseLevel? level}) =>
      AppDatabase.instance.save((db) => db.update(
            'children',
            {
              'band_override': band?.name,
              'course_level': level?.key,
              'chosen_at': chosenNow(),
            },
            where: 'id = ?',
            whereArgs: [id],
          ));

  /// ينقل الطفل لمستوى منهج (بعد ما يخلّص اللي قبله).
  Future<void> setCourseLevel(int id, CourseLevel level) =>
      AppDatabase.instance.save((db) => db.update(
          'children', {'course_level': level.key, 'chosen_at': chosenNow()},
          where: 'id = ?', whereArgs: [id]));

  /// وقت ما يُختار للطفل من فئة ومستوى ونتيجة اختبار: يغلب به الأحدث إن اختير له
  /// على هاتف آخر أيضًا.
  static String chosenNow() => DateTime.now().toUtc().toIso8601String();

  Future<int> completedLessons(int childId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
      "SELECT COUNT(*) AS c FROM progress WHERE child_id = ? AND status = 'done'",
      [childId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<int> totalSecondsUsed(int childId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(seconds), 0) AS s FROM usage_log WHERE child_id = ?',
      [childId],
    );
    return (rows.first['s'] as int?) ?? 0;
  }

  static const _deleted = 'deleted_children';

  /// من حُذفوا من هذا الهاتف، بمعرّفاتهم في السحابة: لا يعيدهم إليه هاتف آخر للأسرة
  /// ما زالوا عليه.
  static Future<List<String>> deleted(DatabaseExecutor db) async {
    final rows =
        await db.query('settings', where: 'key = ?', whereArgs: [_deleted]);
    final saved = rows.firstOrNull?['value'] as String?;
    return saved == null ? const [] : (jsonDecode(saved) as List).cast();
  }

  /// يحذف الطفل وكل بياناته المرتبطة.
  Future<void> delete(int id) =>
      AppDatabase.instance.save((db) => db.transaction((txn) async {
            final rows = await txn.query('children',
                columns: ['cloud_id'], where: 'id = ?', whereArgs: [id]);
            final cloudId = rows.firstOrNull?['cloud_id'] as String?;
            if (cloudId != null) {
              await txn.insert(
                  'settings',
                  {
                    'key': _deleted,
                    'value': jsonEncode([...await deleted(txn), cloudId]),
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace);
            }
            for (final t in [
              'progress',
              'badges',
              'usage_log',
              'placement',
              'review'
            ]) {
              await txn.delete(t, where: 'child_id = ?', whereArgs: [id]);
            }
            // بيانات الطفل في الإعدادات: هدفه، دفتر تدبّره، القاعدة النورانية،
            // حديقته، كتاب تلوينه، دفتر حروفه، نجوم الذاكرة والبالونات والكلمات والجمل
            // والكلمات المخفية، قصصه، سجل صلواته،
            // أعماله في المناسبات، آخر فئة رآها، أيام تدرّبه على السور، أسئلته لولي
            // أمره، أين توقف اليوم، سجل رمضان.
            // «_» في LIKE تطابق أي حرف، فنهرّبها كي لا يمسح الطفل 1 سجل الطفل 12.
            await txn.delete('settings',
                where:
                    r"key IN (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) OR key LIKE ? ESCAPE '\'",
                whereArgs: [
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
                  'ramadan\\_log\\_$id\\_%',
                ]);
            await txn.delete('children', where: 'id = ?', whereArgs: [id]);
          }));
}
