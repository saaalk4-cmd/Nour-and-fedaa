import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'quran_client.dart';
import 'quran_source.dart';

/// تلاوة الآيات محفوظة على الهاتف، لتعمل بلا إنترنت أو بإنترنت ضعيف.
///
/// كل آية تُنزَّل مرة واحدة: حين يسمعها الطفل أول مرة ([ready])، أو قبلها
/// ([prefetch]) لحصة اليوم والتالية ولما يحمّله الأهل. فتكرار الآية للحفظ لا
/// يستهلك الإنترنت، ولا يسكت القارئ بين مرة وأخرى.
class AyahAudioCache {
  AyahAudioCache({
    Future<Directory> Function()? baseDir,
    http.Client? client,
    this.maxBytes = 80 * 1024 * 1024,
    this.stall = const Duration(seconds: 8),
    this.patience = const Duration(seconds: 40),
  })  : _baseDir = baseDir ?? getApplicationSupportDirectory,
        _client = client ?? quranClient();

  final Future<Directory> Function() _baseDir;
  final http.Client _client;
  Directory? _dir;

  /// حد المساحة: تلاوة الفاتحة وجزء عمّ 29 ميجابايت، وآيات الدروس والقصص 30.
  /// حين تمتلئ يُحذف أقدم ما استُعمل، كتلاوة قارئ سابق.
  final int maxBytes;

  /// أطول انتظار بلا وصول أي جزء من الآية.
  final Duration stall;

  /// أطول انتظار لآية تصل ببطء.
  final Duration patience;

  /// ما يُنزَّل الآن: من يطلب الآية نفسها ينتظر التنزيل الجاري ولا يبدأ غيره.
  final _running = <String, Future<File?>>{};

  /// المساحة المستعملة، تُحسب مرة ثم تتبع ما يُحفظ ويُحذف.
  int? _used;

  Future<Directory> _folder() async {
    final d = _dir ??= Directory('${(await _baseDir()).path}/quran_audio');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<File> _fileOf(String url) async => File('${(await _folder()).path}/'
      '${sha1.convert(utf8.encode(url)).toString().substring(0, 16)}.mp3');

  Future<File?> _saved(String url) async {
    final f = await _fileOf(url);
    return await f.exists() && await f.length() > 0 ? f : null;
  }

  /// الآية جاهزة للتشغيل من الهاتف، وتُنزَّل أولًا إن لم تكن محفوظة. ويرمي خطأ إن
  /// لم تصل. وإن لم يجد الهاتف مكانًا لحفظها فالرابط نفسه، ويبثّه المشغّل.
  Future<String> ready(String url) async {
    try {
      final f = await _saved(url) ?? await _download(url).timeout(patience);
      if (f == null) throw QuranDataException('لا تلاوة عند المصدر: $url');
      await _touch(f);
      return f.path;
    } on FileSystemException {
      return url;
    }
  }

  /// وقت آخر استعمال، لحذف الأقدم حين تمتلئ المساحة.
  Future<void> _touch(File f) async {
    try {
      await f.setLastModified(DateTime.now());
    } catch (_) {/* الآية تعمل، ويبقى وقتها القديم */}
  }

  /// يحمّل الناقص فقط، [lanes] آيات معًا، ما دام [keepGoing]. يعيد عدد الآيات
  /// التي حُمّلت الآن. إن انقطع الإنترنت توقف، ويكمل في مرة قادمة. ويرمي
  /// [FileSystemException] إن امتلأ الهاتف.
  Future<int> prefetch(
    Iterable<String> urls, {
    int lanes = 1,
    bool Function()? keepGoing,
  }) async {
    final waiting = urls.toSet().toList();
    var got = 0;
    Object? why; // توقف التنزيل
    Future<void> lane() async {
      while (waiting.isNotEmpty && why == null && (keepGoing?.call() ?? true)) {
        final url = waiting.removeAt(0);
        try {
          if (await _saved(url) != null) continue;
          if (await _download(url) != null) got++;
        } catch (e) {
          why = e;
        }
      }
    }

    await Future.wait([for (var i = 0; i < lanes; i++) lane()]);
    if (why case final FileSystemException full) throw full;
    return got;
  }

  /// هل كل هذه الآيات محفوظة على الهاتف؟
  Future<bool> hasAll(Iterable<String> urls) async {
    try {
      for (final url in urls) {
        if (await _saved(url) == null) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// يحذف ملف آية لم يعمل، فتُنزَّل من جديد.
  Future<void> forget(String url) async {
    try {
      final f = await _saved(url);
      if (f == null) return;
      final size = await f.length();
      await f.delete();
      _used = _used == null ? null : _used! - size;
    } catch (_) {/* تُعاد المحاولة عند تشغيلها التالي */}
  }

  /// null = لا تلاوة عند المصدر لهذا الرابط. ويرمي خطأ إن انقطع الاتصال.
  Future<File?> _download(String url) => _running[url] ??= () async {
        try {
          // ربما وصلت بتنزيل آخر انتهى بينما نبحث عنها.
          if (await _saved(url) case final kept?) return kept;
          final res = await _client
              .send(http.Request('GET', Uri.parse(url)))
              .timeout(stall);
          final type = res.headers['content-type'];
          if (res.statusCode != 200 || (type?.startsWith('text/') ?? false)) {
            // لا يبقى الاتصال مفتوحًا على رد لا نقرؤه.
            unawaited(res.stream.listen((_) {}).cancel());
            return null;
          }
          final sound = BytesBuilder(copy: false);
          await for (final part in res.stream.timeout(stall)) {
            sound.add(part);
          }
          if (sound.isEmpty) return null;
          final f = await _fileOf(url);
          await _makeRoom(sound.length);
          final size = sound.length;
          final tmp = File('${f.path}.part');
          try {
            await tmp.writeAsBytes(sound.takeBytes(), flush: true);
            await tmp.rename(f.path);
          } on FileSystemException {
            // نصف آية لا تنفع، وتأخذ ما بقي من المكان. ومن يعيد المحاولة يبدأ بعد حذفها.
            try {
              await tmp.delete();
            } on FileSystemException {/* لم يُكتب أصلًا */}
            rethrow;
          }
          _used = _used! + size;
          return f;
        } finally {
          unawaited(_running.remove(url));
        }
      }();

  /// يفسح مكانًا للآية الجديدة: يحذف أقدم ما استُعمل حتى يبقى عُشر المساحة خاليًا.
  Future<void> _makeRoom(int need) async {
    final folder = await _folder();
    if (_used case final used? when used + need <= maxBytes) return;
    final files = <(File, FileStat)>[
      await for (final e in folder.list())
        if (e is File) (e, await e.stat())
    ];
    var used = files.fold(0, (n, f) => n + f.$2.size);
    if (used + need > maxBytes) {
      files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      for (final (f, stat) in files) {
        if (used + need <= maxBytes * 0.9) break;
        try {
          await f.delete();
          used -= stat.size;
        } catch (e) {
          debugPrint('old ayah audio not deleted: $e');
        }
      }
    }
    _used = used;
  }
}
