import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// تسجيلات «سمّعني»: تبقى على هذا الجهاز فقط ولا تُرفع لأي مكان.
/// آخر تسجيل لكل آية فقط، مع تقييم الطفل لنفسه (1–3 نجوم).
class RecitationStore {
  RecitationStore({Future<Directory> Function()? baseDir})
      : _baseDir = baseDir ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _baseDir;

  Future<Directory> _root() async =>
      Directory('${(await _baseDir()).path}/recitations');

  Future<Directory> _childDir(int childId) async {
    final d = Directory('${(await _root()).path}/c$childId');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static String _key(int surah, int ayah) => 's${surah}_a$ayah';

  /// مسار ملف التسجيل (قد لا يكون موجودًا بعد).
  Future<String> pathFor(int childId, int surah, int ayah) async =>
      '${(await _childDir(childId)).path}/${_key(surah, ayah)}.m4a';

  Future<bool> has(int childId, int surah, int ayah) async {
    final f = File(await pathFor(childId, surah, ayah));
    return await f.exists() && await f.length() > 0;
  }

  Future<File> _index(int childId) async =>
      File('${(await _childDir(childId)).path}/index.json');

  Future<Map<String, dynamic>> _read(int childId) async {
    try {
      final f = await _index(childId);
      if (!await f.exists()) return {};
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  /// تقييم الطفل لآخر تسجيل من كل آية قيّمها في السورة.
  Future<Map<int, int>> stars(int childId, int surah) async {
    final start = 's${surah}_a';
    return {
      for (final e in (await _read(childId)).entries)
        if (e.key.startsWith(start))
          int.parse(e.key.substring(start.length)): e.value as int,
    };
  }

  Future<void> rate(int childId, int surah, int ayah, int stars) async {
    final m = await _read(childId)
      ..[_key(surah, ayah)] = stars.clamp(1, 3);
    await (await _index(childId)).writeAsString(jsonEncode(m));
  }

  /// تسجيل جديد يُلغي تقييم القديم.
  Future<void> clearRating(int childId, int surah, int ayah) async {
    final m = await _read(childId)
      ..remove(_key(surah, ayah));
    await (await _index(childId)).writeAsString(jsonEncode(m));
  }

  /// أرقام الآيات المسجَّلة في كل سورة.
  Future<Map<int, Set<int>>> recorded(int childId) async {
    final out = <int, Set<int>>{};
    await for (final f in (await _childDir(childId)).list()) {
      final m = RegExp(r's(\d+)_a(\d+)\.m4a$').firstMatch(f.path);
      if (m == null || (await f.stat()).size == 0) continue;
      (out[int.parse(m[1]!)] ??= {}).add(int.parse(m[2]!));
    }
    return out;
  }

  Future<void> deleteChild(int childId) async {
    final d = Directory('${(await _root()).path}/c$childId');
    if (await d.exists()) await d.delete(recursive: true);
  }

  /// عند حذف الحساب: كل التسجيلات من الجهاز.
  Future<void> deleteAll() async {
    final d = await _root();
    if (await d.exists()) await d.delete(recursive: true);
  }
}
