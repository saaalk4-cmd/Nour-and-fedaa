import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/hifz_sky.dart';
import '../db/app_database.dart';
import '../quran/quran_source.dart' show kKnownAyahCounts;
import 'settings_repository.dart';
import 'usage_repository.dart' show dayKey;

/// «سماء حفظي»: حال كل سورة من الفاتحة وجزء عمّ لطفل بعينه.
///
/// أختام ولي الأمر تُحفظ في جدول الشارات (`hifz_112`)، فتنتقل مع حساب الأسرة
/// إلى الجهاز الجديد كباقي شارات الطفل.
class HifzRepository {
  HifzRepository({AssetBundle? bundle, SettingsRepository? settings})
      : _bundle = bundle ?? rootBundle,
        _settings = settings ?? SettingsRepository();

  final AssetBundle _bundle;
  final SettingsRepository _settings;

  static const sealPrefix = 'hifz_';

  Future<SurahIndex>? _index;

  Future<SurahIndex> index() => _index ??= () async {
        try {
          return SurahIndex.fromJsonString(await _bundle
              .loadString('assets/content/surah_index.json', cache: false));
        } catch (_) {
          _index = null;
          rethrow;
        }
      }();

  /// [due]: الدروس المستحقة للمراجعة اليوم. [today]: دروس حصة اليوم.
  Future<HifzSky> sky(
    int childId, {
    List<String> due = const [],
    List<String> today = const [],
  }) async {
    final idx = await index();
    final db = await AppDatabase.instance.database;
    final own = await log(childId);
    final days = <int, Set<String>>{
      for (final e in own.days.entries) e.key: {...e.value}
    };
    // الدرس يتلو سورته كلها، فمن أتمّه أتمّ مقاطعها.
    final whole = <int>{};
    final done = await db.query('progress',
        columns: ['lesson_id', 'completed_at'],
        where: "child_id = ? AND status = 'done'",
        whereArgs: [childId]);
    for (final r in done) {
      final at = DateTime.tryParse((r['completed_at'] as String?) ?? '');
      // درس قديم بلا تاريخ: يوم واحد على الأقل.
      final day = at == null ? '' : dayKey(at);
      for (final n in idx.lessons[r['lesson_id']] ?? const <int>[]) {
        (days[n] ??= {}).add(day);
        whole.add(n);
      }
    }
    final sealed = await seals(childId);
    final dueOf = <int, String>{};
    for (final id in due) {
      final surahs = idx.lessons[id];
      if (surahs != null) dueOf.putIfAbsent(surahs.first, () => id);
    }
    int? current;
    for (final id in today) {
      current ??= idx.lessons[id]?.first;
    }
    return HifzSky([
      for (final n in idx.order)
        SurahLight(
          surah: n,
          name: idx.names[n]!,
          ayahs: kKnownAyahCounts[n]!,
          days: days[n]?.length ?? 0,
          done: {
            for (var i = 0; i < surahParts(kKnownAyahCounts[n]!).length; i++)
              if (whole.contains(n) || (own.parts[n]?.contains(i) ?? false)) i
          },
          lastPart: own.last[n],
          sealedOn: sealed[n],
          dueLesson: dueOf[n],
        ),
    ], current: current);
  }

  Future<HifzLog> log(int childId) async =>
      HifzLog.decode(await _settings.read(HifzLog.key(childId)));

  /// تدرّب الطفل اليوم على هذه السور (استمع إليها، أو سمّعها، أو أتمّ لعبتها).
  /// [parts]: ما أتمّه من مقاطع السورة الطويلة، وتكون حينها وحدها في [surahs].
  Future<void> practiced(int childId, List<int> surahs,
      {Iterable<int> parts = const [], DateTime? now}) {
    final day = dayKey(now ?? DateTime.now());
    return _change(childId, (log) {
      final after = surahs.fold(log, (l, n) => l.add(n, day));
      return parts.isEmpty ? after : after.addParts(surahs.single, parts);
    });
  }

  /// فتح الطفل هذا المقطع من سورة طويلة، فيعود إليه المرة القادمة.
  Future<void> openPart(int childId, int surah, int part) =>
      _change(childId, (log) => log.at(surah, part));

  Future<void> _last = Future.value();

  /// التعديلات بالترتيب، فلا يمحو تعديلٌ ما كتبه تعديل قبله بلحظة.
  Future<void> _change(int childId, HifzLog Function(HifzLog) edit) {
    final mine = _last.then((_) async {
      final before = await log(childId);
      final after = edit(before);
      if (identical(after, before)) return;
      await _settings.write(HifzLog.key(childId), after.encode());
    });
    _last = mine.catchError((_) {});
    return mine;
  }

  /// السور التي ختمها ولي الأمر، ويوم ختم كل منها.
  Future<Map<int, DateTime>> seals(int childId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('badges',
        columns: ['badge_id', 'earned_at'],
        where: r"child_id = ? AND badge_id LIKE ? ESCAPE '\'",
        whereArgs: [childId, 'hifz\\_%']);
    return {
      for (final r in rows)
        if (int.tryParse(
                (r['badge_id']! as String).substring(sealPrefix.length))
            case final int n)
          n: DateTime.tryParse(r['earned_at']! as String) ?? DateTime(2026)
    };
  }

  /// يضع ولي الأمر ختم الحفظ (الختم القائم يبقى بتاريخه).
  Future<void> seal(int childId, int surah, {DateTime? on}) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'badges',
      {
        'child_id': childId,
        'badge_id': '$sealPrefix$surah',
        'earned_at': (on ?? DateTime.now()).toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> unseal(int childId, int surah) async {
    final db = await AppDatabase.instance.database;
    await db.delete('badges',
        where: 'child_id = ? AND badge_id = ?',
        whereArgs: [childId, '$sealPrefix$surah']);
  }
}
