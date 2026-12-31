import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/course_level.dart';
import '../db/app_database.dart';
import '../repositories/child_repository.dart';
import 'cloud_id.dart';
import 'cloud_store.dart';

/// ما يختاره للطفل أهله أو اختباره: فئته ومستواه ونتيجته، ومتى. يُكتب معًا، ويغلب
/// فيه الأحدث.
const chosenFields = {
  'band_override',
  'course_level',
  'placement',
  'chosen_at'
};

/// تحويل بيانات طفل (الملف، التقدّم، المستوى، الشارات، المراجعة) إلى مستند
/// واحد للسحابة، ودمج مستند سحابي في القاعدة المحلية.
///
/// قاعدة الدمج: ما فعله الطفل على أي هاتف يُضاف ولا يُحذف منه شيء، ونجومه نجوم
/// دروسه كلها. وما اختير له ([chosenFields]) يغلب فيه الأحدث.
class ChildSnapshot {
  Future<Map<String, dynamic>?> export(int childId) async {
    final db = await AppDatabase.instance.database;
    final rows =
        await db.query('children', where: 'id = ?', whereArgs: [childId]);
    if (rows.isEmpty) return null;
    final c = rows.first;
    var cloudId = c['cloud_id'] as String?;
    if (cloudId == null) {
      final id = cloudId = newCloudId();
      await AppDatabase.instance.save((db) => db.update(
          'children', {'cloud_id': id},
          where: 'id = ?', whereArgs: [childId]));
    }
    Future<List<Map<String, Object?>>> q(String t) =>
        db.query(t, where: 'child_id = ?', whereArgs: [childId]);

    return {
      'cloud_id': cloudId,
      'nickname': c['nickname'],
      'avatar': c['avatar'],
      'birth_year': c['birth_year'],
      'birth_month': c['birth_month'],
      'band_override': c['band_override'],
      'course_level': c['course_level'],
      'chosen_at': c['chosen_at'],
      'stars': c['stars'],
      'points': c['points'],
      'progress': {
        for (final r in await q('progress'))
          r['lesson_id']! as String: {
            'status': r['status'],
            'score': r['score'],
            'completed_at': r['completed_at'],
            if (r['mistakes'] != null) 'mistakes': r['mistakes'],
          }
      },
      'placement': {
        for (final r in await q('placement')) r['track']! as String: r['level']
      },
      'badges': {
        for (final r in await q('badges'))
          r['badge_id']! as String: r['earned_at']
      },
      'review': {
        for (final r in await q('review'))
          r['lesson_id']! as String: {'box': r['box'], 'due_day': r['due_day']}
      },
    };
  }

  /// المستند بلا أختام رُفعت بعد أن وُضعت، وقد يعيدها إليه هاتف لم يعرف برفعها.
  static Map<String, dynamic> withoutLifted(Map<String, dynamic> d) => {
        ...d,
        'badges': {
          for (final MapEntry(:key, :value)
              in ((d['badges'] as Map?) ?? const {}).entries)
            if (!_isLifted(d, key as String, value)) key: value
        }
      };

  static bool _isLifted(Map<String, dynamic> d, String badge, Object? earned) {
    final at =
        DateTime.tryParse((d['lifted'] as Map?)?[badge] as String? ?? '');
    final then = DateTime.tryParse(earned as String? ?? '');
    return at != null && then != null && !then.isAfter(at);
  }

  /// ما في [mine] وليس في [theirs]، مستند السحابة (null: لا يُعرف ما فيها بعد).
  /// و[chosen]: ومعه ما اختير للطفل، فقد اختير الآن.
  static Map<String, dynamic> lacking(
      Map<String, dynamic> mine, Map<String, dynamic>? theirs,
      {bool chosen = false}) {
    final choices = chosen || theirs != null && _choseLater(mine, theirs);
    return {
      for (final MapEntry(:key, :value) in mine.entries)
        if (chosenFields.contains(key)) ...{
          if (choices) key: value
        } else if (collectedFields.contains(key)) ...{
          if (_more(value as Map<String, dynamic>, theirs?[key] as Map?)
              case final more when more.isNotEmpty)
            key: more
        } else if (theirs?[key] != value)
          key: value
    };
  }

  /// ما في [mine] من بنود وليس في [theirs]، وما رُوجع منها بعده.
  static Map<String, dynamic> _more(Map<String, dynamic> mine, Map? theirs) => {
        for (final MapEntry(:key, :value) in mine.entries)
          if (switch (theirs?[key]) {
            null => true,
            {'due_day': final String due} => _isLater(value['due_day'], due),
            _ => false,
          })
            key: value
      };

  static bool _isLater(Object? day, Object? than) =>
      day is String && than is String && day.compareTo(than) > 0;

  static bool _choseLater(
      Map<String, dynamic> mine, Map<String, dynamic> theirs) {
    if (!theirs.containsKey('placement')) return true;
    final at = _time(mine), then = _time(theirs);
    if (at != null && (then == null || at.isAfter(then))) return true;
    return mine['band_override'] == theirs['band_override'] &&
        _level(mine) > _level(theirs);
  }

  static DateTime? _time(Map<String, Object?> child) =>
      DateTime.tryParse(child['chosen_at'] as String? ?? '');

  static int _level(Map<String, Object?> child) =>
      CourseLevel.byKey(child['course_level'] as String?)?.index ?? -1;

  /// يضيف إلى الهاتف ما في مستند سحابي وليس عليه. يعيد: هل كان فيه جديد؟
  Future<bool> merge(Map<String, dynamic> d) =>
      AppDatabase.instance.save((db) => db.transaction((txn) async {
            final cloudId = d['cloud_id'] as String;
            final had = (await txn.query('children',
                    where: 'cloud_id = ?', whereArgs: [cloudId]))
                .firstOrNull;
            if (had == null &&
                (!_isWhole(d) ||
                    (await ChildRepository.deleted(txn)).contains(cloudId))) {
              return false;
            }
            var news = had == null;
            final id = had?['id'] as int? ??
                await txn.insert('children', {
                  'nickname': d['nickname'],
                  'avatar': d['avatar'] ?? 'star',
                  'birth_year': d['birth_year'],
                  'birth_month': d['birth_month'],
                  'band_override': d['band_override'],
                  'course_level': d['course_level'],
                  'chosen_at': d['chosen_at'],
                  'points': (d['points'] as num?)?.toInt() ?? 0,
                  'cloud_id': cloudId,
                });

            Map<String, dynamic> m(String k) =>
                Map<String, dynamic>.from((d[k] as Map?) ?? const {});
            Future<Map<String, Map<String, Object?>>> here(
                    String table, String key) async =>
                {
                  for (final r in await txn
                      .query(table, where: 'child_id = ?', whereArgs: [id]))
                    r[key]! as String: r
                };
            final adds = txn.batch();

            final done = await here('progress', 'lesson_id');
            for (final MapEntry(key: lesson, :value) in m('progress').entries) {
              if (done.containsKey(lesson)) continue;
              final v = Map<String, dynamic>.from(value as Map);
              adds.insert('progress', {
                'child_id': id,
                'lesson_id': lesson,
                'status': v['status'] ?? 'done',
                'score': (v['score'] as num?)?.toInt() ?? 0,
                'completed_at': v['completed_at'],
                'mistakes': (v['mistakes'] as num?)?.toInt(),
              });
              news = true;
            }

            final won = await here('badges', 'badge_id');
            won.removeWhere((badge, row) {
              if (!_isLifted(d, badge, row['earned_at'])) return false;
              adds.delete('badges',
                  where: 'child_id = ? AND badge_id = ?',
                  whereArgs: [id, badge]);
              return news = true;
            });
            for (final MapEntry(key: badge, :value) in m('badges').entries) {
              if (won.containsKey(badge)) continue;
              adds.insert('badges',
                  {'child_id': id, 'badge_id': badge, 'earned_at': value});
              news = true;
            }

            final reviews = await here('review', 'lesson_id');
            for (final MapEntry(key: lesson, :value) in m('review').entries) {
              final v = Map<String, dynamic>.from(value as Map);
              final ours = reviews[lesson];
              if (ours != null && !_isLater(v['due_day'], ours['due_day'])) {
                continue;
              }
              adds.insert(
                  'review',
                  {
                    'child_id': id,
                    'lesson_id': lesson,
                    'box': (v['box'] as num?)?.toInt() ?? 0,
                    'due_day': v['due_day'],
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace);
              news = true;
            }

            // نتيجة الاختبار واحدة: تؤخذ كلها أو لا يؤخذ منها شيء.
            final at = _time(d), then = had == null ? null : _time(had);
            final later = at != null && (then == null || at.isAfter(then));
            final placement = m('placement');
            final tested = <String, Object?>{
              for (final e in (await here('placement', 'track')).entries)
                e.key: e.value['level']
            };
            if (placement.isNotEmpty &&
                (later || tested.isEmpty) &&
                !mapEquals(placement, tested)) {
              adds.delete('placement', where: 'child_id = ?', whereArgs: [id]);
              for (final MapEntry(key: track, value: level)
                  in placement.entries) {
                adds.insert('placement',
                    {'child_id': id, 'track': track, 'level': level});
              }
              news = true;
            }
            await adds.commit(noResult: true);

            final score = (await txn.rawQuery(
                    'SELECT SUM(score) AS stars FROM progress WHERE child_id = ?',
                    [id]))
                .first['stars'] as int?;
            final now = <String, Object?>{
              'stars': [
                had?['stars'] as int? ?? 0,
                (d['stars'] as num?)?.toInt() ?? 0,
                score ?? 0
              ].reduce((a, b) => a > b ? a : b),
              if (had != null) ..._choices(had, d, later: later),
            };
            if (had == null || now.entries.any((e) => had[e.key] != e.value)) {
              await txn
                  .update('children', now, where: 'id = ?', whereArgs: [id]);
              news = true;
            }
            return news;
          }));

  /// هل يكفي المستند ليُعرف منه الطفل؟ ما يصل إلى مستند حُذف درسٌ أو درسان، حتى
  /// يكمله هاتف ما زال الطفل عليه.
  static bool _isWhole(Map<String, dynamic> d) =>
      d['nickname'] is String &&
      d['birth_year'] is num &&
      d['birth_month'] is num;

  /// فئة الطفل ومستواه بعد ما اختير له في السحابة: الأحدث. وفي الفئة نفسها لا يرجع
  /// مستواه إلى الوراء.
  static Map<String, Object?> _choices(
          Map<String, Object?> ours, Map<String, dynamic> theirs,
          {required bool later}) =>
      {
        if (later) ...{
          'band_override': theirs['band_override'],
          'chosen_at': theirs['chosen_at'],
        },
        if (ours['band_override'] == theirs['band_override'])
          'course_level': _level(theirs) > _level(ours)
              ? theirs['course_level']
              : ours['course_level']
        else if (later)
          'course_level': theirs['course_level'],
      };
}
