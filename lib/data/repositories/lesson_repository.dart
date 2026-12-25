import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/age_band.dart';
import '../../domain/lesson.dart';

/// يحمّل الدروس من ملفات JSON في assets/content/lessons.
/// يمكن لاحقًا جلبها من Firebase دون تغيير الواجهة.
class LessonRepository {
  LessonRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, Lesson> _cache = {};

  Future<Lesson> byId(String id) async {
    final cached = _cache[id];
    if (cached != null) return cached;
    // الدرس نفسه يبقى في [_cache]، فلا يبقى نص ملفه في الذاكرة معه.
    final raw = await _bundle.loadString('assets/content/lessons/$id.json',
        cache: false);
    return _cache[id] = Lesson.fromJsonString(raw);
  }

  Future<List<(String, String?, String)>>? _index;

  /// فهرس الدروس (المعرّف، القسم، الفئة) من lesson_index.json، عشان منفتحش
  /// كل ملفات الدروس على الموبايلات الضعيفة. لو الفهرس مش موجود نرجع لقايمة الملفات.
  Future<List<(String, String?, String)>> _lessonIndex() =>
      _index ??= () async {
        try {
          final j = jsonDecode(await _bundle.loadString(
              'assets/content/lesson_index.json',
              cache: false)) as Map;
          return [
            for (final r in j['lessons'] as List)
              (r[0] as String, r[1] as String?, r[2] as String)
          ];
        } catch (_) {
          final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
          final ids = manifest
              .listAssets()
              .where((a) =>
                  a.startsWith('assets/content/lessons/') &&
                  a.endsWith('.json'))
              .map((a) => a.split('/').last.replaceAll('.json', ''))
              .toList()
            ..sort();
          final out = <(String, String?, String)>[];
          for (final id in ids) {
            final l = await byId(id);
            out.add((id, l.section, l.band.name));
          }
          return out;
        }
      }();

  /// معرّفات دروس الفئة كلها، في الحصص والأقسام.
  Future<Set<String>> idsOf(AgeBand band) async => {
        for (final (id, _, b) in await _lessonIndex())
          if (b == band.name) id
      };

  /// القسم ← معرّفات دروسه للفئة، بلا فتح ملف درس.
  Future<Map<String, Set<String>>> idsBySection(AgeBand band) async {
    final out = <String, Set<String>>{};
    for (final (id, section, b) in await _lessonIndex()) {
      if (section != null && b == band.name) (out[section] ??= {}).add(id);
    }
    return out;
  }

  /// دروس القسم للفئة المحددة، مرتبة بالمستوى ثم بالمعرّف (الترتيب مستقر).
  Future<List<Lesson>> bySection(String section, AgeBand band) async {
    final out = <Lesson>[];
    for (final (id, sec, b) in await _lessonIndex()) {
      if (sec != section || b != band.name) continue;
      final l = await byId(id);
      if (l.section == section && l.band == band) out.add(l);
    }
    // ترتيب مستقر: المستوى أولًا، ويبقى ترتيب المعرّف داخل المستوى.
    final indexed = out.asMap().entries.toList()
      ..sort((a, b) {
        final c = a.value.level.compareTo(b.value.level);
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    return [for (final e in indexed) e.value];
  }
}
