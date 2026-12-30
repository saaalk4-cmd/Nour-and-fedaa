import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../db/app_database.dart';

/// تسجيلات «سمّعني»: تبقى على هذا الجهاز فقط ولا تُرفع لأي مكان.
/// آخر تسجيل لكل آية فقط، مع تقييم الطفل لنفسه (1–3 نجوم).
class RecitationStore {
  RecitationStore({Future<Directory> Function()? baseDir})
      : _baseDir = baseDir ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _baseDir;

  Future<Directory> _root() async =>
      Directory('${(await _baseDir()).path}/recitations');

  Future<Directory> _childDir(int childId) async =>
      Directory('${(await _root()).path}/c$childId');

  static String _key(int surah, int ayah) => 's${surah}_a$ayah';

  /// ملف في مجلد الطفل، قد لا يكون موجودًا بعد.
  Future<File> _file(int childId, String name) async {
    final d = await _childDir(childId);
    if (!await d.exists()) await d.create(recursive: true);
    return File('${d.path}/$name');
  }

  /// مسار تسجيل الآية.
  Future<String> pathFor(int childId, int surah, int ayah) async =>
      (await _file(childId, '${_key(surah, ayah)}.m4a')).path;

  Future<File> _new(int childId) => _file(childId, 'new.m4a');

  /// هنا يسجّل الطفل، ثم يحلّ ما سجّله محل القديم إن اكتمل ([keep]). وما بقي من
  /// محاولة خرج في وسطها لا يُحسب لهذه.
  Future<String> newPath(int childId) async {
    final f = await _new(childId);
    if (await f.exists()) await f.delete();
    return f.path;
  }

  /// ما سُجّل الآن يصير تسجيل الآية، ويسقط تقييم القديم. ومحاولة لم تكتمل (هاتف
  /// امتلأ في وسطها، أو توقفت قبل أن يصل منها صوت) يبقى معها القديم كما هو.
  Future<bool> keep(int childId, int surah, int ayah) async {
    final f = await _new(childId);
    if (!await f.exists()) return false;
    // المسجّل يختم الملف بفهرسه حين ينتهي، ولا يُسمع بدونه.
    if (!latin1.decode(await f.readAsBytes()).contains('moov')) return false;
    await f.rename(await pathFor(childId, surah, ayah));
    await _write(
        childId,
        await _read(childId)
          ..remove(_key(surah, ayah)));
    return true;
  }

  /// هل على الهاتف مكان لتسجيل؟
  Future<bool> hasRoom() async {
    final f = File('${(await _root()).path}/room');
    try {
      await f.parent.create(recursive: true);
      await f.writeAsBytes(Uint8List(256 * 1024), flush: true);
      return true;
    } on FileSystemException {
      return false;
    } finally {
      try {
        await f.delete();
      } on FileSystemException {/* لم يُكتب أصلًا */}
    }
  }

  Future<File> _index(int childId) => _file(childId, 'index.json');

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

  Future<void> rate(int childId, int surah, int ayah, int stars) async =>
      _write(
          childId,
          await _read(childId)
            ..[_key(surah, ayah)] = stars.clamp(1, 3));

  /// يُكتب في ملف جديد ثم يحلّ محل القديم: هاتف بلا مكان يفرغ ما يُكتب فوقه، فيضيع
  /// تقييم كل ما سجّله. ويعرف الطفل أنه لم يُحفظ من `SaveNotice`.
  Future<void> _write(int childId, Map<String, dynamic> stars) async {
    try {
      final index = await _index(childId);
      final next = File('${index.path}.part');
      await next.writeAsString(jsonEncode(stars), flush: true);
      await next.rename(index.path);
    } on FileSystemException {
      AppDatabase.instance.notSaved.value++;
    }
  }

  /// أرقام الآيات المسجَّلة في كل سورة.
  Future<Map<int, Set<int>>> recorded(int childId) async {
    final out = <int, Set<int>>{};
    final folder = await _childDir(childId);
    if (!await folder.exists()) return out;
    await for (final f in folder.list()) {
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
