import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/age_band.dart';
import '../../domain/level_check.dart';
import '../db/app_database.dart';
import 'child_repository.dart';
import 'lesson_repository.dart';

class PlacementRepository {
  PlacementRepository({AssetBundle? bundle, LessonRepository? lessons})
      : _bundle = bundle ?? rootBundle,
        _lessons = lessons ?? LessonRepository(bundle: bundle);

  final AssetBundle _bundle;
  final LessonRepository _lessons;

  /// اختبار الفئة، أو null إن لم يوجد (مثل البراعم: يبدؤون من البداية).
  /// الملف إشارات إلى خطوات في الدروس، فلا يختلف سؤال هنا عن أصله هناك.
  Future<LevelCheck?> checkFor(AgeBand band) async {
    final String raw;
    try {
      raw = await _bundle.loadString(
          'assets/content/levelcheck/${band.name}.json',
          cache: false);
    } on FlutterError {
      return null;
    }
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return LevelCheck(
      band: band,
      questions: [
        for (final q in (j['questions'] as List).cast<Map<String, dynamic>>())
          LevelQuestion(
              await _lessons.byId(q['lesson'] as String), q['step'] as int),
      ],
      surahs: await _lessons.bySection('quran', band),
    );
  }

  /// صفوف الجدول غير المسارات: فئة الاختبار (بأصغر عمر فيها)، وكل سورة محفوظة.
  static const _band = 'band', _surah = 'surah_';

  /// يحفظ [result] مكان أي نتيجة سابقة للطفل.
  Future<void> save(int childId, Placement result) async {
    final rows = {
      if (result.band case final b?) _band: b.minAge,
      ...result.levels,
      for (final s in result.surahs) '$_surah$s': 1,
    };
    await AppDatabase.instance.save((db) => db.transaction((txn) async {
          await txn
              .delete('placement', where: 'child_id = ?', whereArgs: [childId]);
          for (final e in rows.entries) {
            await txn.insert('placement',
                {'child_id': childId, 'track': e.key, 'level': e.value});
          }
          await txn.update(
              'children', {'chosen_at': ChildRepository.chosenNow()},
              where: 'id = ?', whereArgs: [childId]);
        }));
  }

  /// نتيجة الطفل، فارغة إن لم يُجرِ الاختبار.
  Future<Placement> of(int childId) async {
    final db = await AppDatabase.instance.database;
    final rows = {
      for (final r in await db
          .query('placement', where: 'child_id = ?', whereArgs: [childId]))
        r['track']! as String: r['level']! as int,
    };
    final age = rows.remove(_band);
    return Placement(
      band: age == null ? null : bandForAge(age),
      levels: {
        for (final e in rows.entries)
          if (!e.key.startsWith(_surah)) e.key: e.value
      },
      surahs: {
        for (final k in rows.keys)
          if (k.startsWith(_surah)) int.parse(k.substring(_surah.length))
      },
    );
  }
}
