import 'dart:io';

import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// تلاوة الآيات محفوظة على الهاتف، لتعمل الحصة بلا إنترنت أو بإنترنت ضعيف.
/// تُحمَّل مسبقًا تلاوة حصة اليوم والتالية فقط، وبحد أقصى للمساحة.
class AyahAudioCache {
  AyahAudioCache({Future<Directory> Function()? baseDir, http.Client? client})
      : _baseDir = baseDir ?? getApplicationSupportDirectory,
        _client = client ?? http.Client();

  final Future<Directory> Function() _baseDir;
  final http.Client _client;
  Directory? _dir;

  /// حد المساحة: يكفي عشرات السور القصيرة، ولا يثقل الهواتف محدودة المساحة.
  static const maxBytes = 60 * 1024 * 1024;

  Future<Directory> _folder() async {
    final d = _dir ??= Directory('${(await _baseDir()).path}/quran_audio');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  String _name(String url) =>
      '${sha1.convert(utf8.encode(url)).toString().substring(0, 16)}.mp3';

  /// المسار المحلي إن كانت الآية محفوظة، وإلا الرابط نفسه.
  Future<String> resolve(String url) async {
    try {
      final f = File('${(await _folder()).path}/${_name(url)}');
      if (await f.exists() && await f.length() > 0) return f.path;
    } catch (_) {/* بلا تخزين: نشغّل من الرابط */}
    return url;
  }

  Future<int> _usedBytes(Directory d) async {
    var n = 0;
    await for (final e in d.list()) {
      if (e is File) n += await e.length();
    }
    return n;
  }

  /// يحمّل الناقص فقط. يعيد عدد الآيات التي حُمّلت الآن.
  Future<int> prefetch(Iterable<String> urls) async {
    final d = await _folder();
    var used = await _usedBytes(d);
    var got = 0;
    for (final url in urls.toSet()) {
      final f = File('${d.path}/${_name(url)}');
      if (await f.exists() && await f.length() > 0) continue;
      if (used >= maxBytes) break;
      try {
        final r = await _client.get(Uri.parse(url));
        if (r.statusCode != 200 || r.bodyBytes.isEmpty) continue;
        final tmp = File('${f.path}.part');
        await tmp.writeAsBytes(r.bodyBytes, flush: true);
        await tmp.rename(f.path);
        used += r.bodyBytes.length;
        got++;
      } catch (_) {
        break; // انقطع الإنترنت: نكمل في مرة قادمة
      }
    }
    return got;
  }
}
