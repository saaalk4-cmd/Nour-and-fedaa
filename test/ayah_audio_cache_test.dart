import 'dart:async';
import 'dart:io';

import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers/full_disk.dart';

/// مصدر وهمي يعدّ ما طُلب منه، وحجم كل آية عنده 4 بايت.
class _Cdn {
  final asked = <String>[];

  /// ما يردّ به بدل الآية (خطأ من الخادم مثلًا، أو انقطاع).
  final odd = <String, FutureOr<http.Response> Function()>{};

  /// تنزيل ينتظر أن يسمح به الاختبار.
  Completer<void>? gate;

  http.Client get client => MockClient((req) async {
        final url = '${req.url}';
        asked.add(url);
        await gate?.future;
        return await odd[url]?.call() ??
            http.Response.bytes([1, 2, 3, 4], 200,
                headers: {'content-type': 'audio/mpeg'});
      });
}

String _ayah(int i) => 'https://cdn.example/ayah/$i.mp3';

/// لمن ينزّل مقدّمًا أن يعرف أن الهاتف امتلأ، لا أن الإنترنت انقطع.
final _noRoom = throwsA(isA<FileSystemException>());

/// هاتف مشغول: ما دام [answer] لم يكتمل، يصل ردّه على «هل الآية محفوظة؟» متأخرًا.
final class _BusyPhone extends IOOverrides {
  Completer<void>? answer;
  var looked = 0;

  @override
  File createFile(String path) => _LateFile(this, super.createFile(path));
}

class _LateFile extends Fake implements File {
  _LateFile(this.phone, this.file);

  final _BusyPhone phone;
  final File file;

  @override
  String get path => file.path;

  @override
  Future<bool> exists() async {
    final there = await file.exists();
    phone.looked++;
    await phone.answer?.future;
    return there;
  }

  @override
  Future<int> length() => file.length();

  @override
  Future<File> writeAsBytes(List<int> bytes,
          {FileMode mode = FileMode.write, bool flush = false}) =>
      file.writeAsBytes(bytes, mode: mode, flush: flush);

  @override
  Future<File> rename(String newPath) => file.rename(newPath);
}

void main() {
  late Directory dir;
  late _Cdn cdn;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('buraq_audio');
    cdn = _Cdn();
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  AyahAudioCache cache({
    int maxBytes = 1000,
    Duration stall = const Duration(seconds: 5),
  }) =>
      AyahAudioCache(
          baseDir: () async => dir,
          client: cdn.client,
          maxBytes: maxBytes,
          stall: stall);

  List<File> files() => dir.listSync(recursive: true).whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('an ayah is downloaded the first time, then always plays from the phone',
      () async {
    final c = cache();
    final local = await c.ready(_ayah(1));
    expect(local, startsWith(dir.path));
    expect(await File(local).readAsBytes(), [1, 2, 3, 4]);
    for (var i = 0; i < 4; i++) {
      expect(await c.ready(_ayah(1)), local);
    }
    expect(cdn.asked, [_ayah(1)]);
    // وبعد إغلاق التطبيق وفتحه أيضًا.
    expect(await cache().ready(_ayah(1)), local);
    expect(cdn.asked, hasLength(1));
  });

  test('two who want the same ayah share one download', () async {
    final c = cache();
    cdn.gate = Completer();
    final both = Future.wait([c.ready(_ayah(1)), c.ready(_ayah(1))]);
    final ahead = c.prefetch([_ayah(1), _ayah(2)]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    cdn.gate!.complete();
    final paths = await both;
    expect(paths.toSet(), hasLength(1));
    expect(await ahead, 2);
    expect(cdn.asked, [_ayah(1), _ayah(2)]);
  });

  test('an ayah that arrives while the phone looks for it is not fetched again',
      () async {
    final phone = _BusyPhone();
    await IOOverrides.runWithIOOverrides(() async {
      final c = cache();
      cdn.gate = Completer();
      final playing = c.ready(_ayah(1));
      while (cdn.asked.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      phone
        ..looked = 0
        ..answer = Completer();
      final ahead = c.prefetch([_ayah(1)]);
      while (phone.looked == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      cdn.gate!.complete();
      await playing;
      phone.answer!.complete();
      await ahead;
    }, phone);
    expect(cdn.asked, [_ayah(1)]);
  });

  test('an ayah that does not arrive says so, and saves nothing', () async {
    final c = cache(stall: const Duration(milliseconds: 60));
    final odd = <FutureOr<http.Response> Function()>[
      () => throw const SocketException('offline'),
      // غير موجودة عند المصدر.
      () => http.Response('', 404),
      // صفحة دخول شبكة عامة مكان الصوت: لا تُحفظ على أنها تلاوة.
      () => http.Response('<html>login</html>', 200,
          headers: {'content-type': 'text/html; charset=utf-8'}),
      () => http.Response.bytes(const [], 200),
      // اتصال معلّق لا يصل منه شيء.
      () => Completer<http.Response>().future,
    ];
    for (final (i, answer) in odd.indexed) {
      cdn.odd[_ayah(i)] = answer;
      await expectLater(c.ready(_ayah(i)), throwsException, reason: '$i');
    }
    expect(files(), isEmpty);
    // وحين يعود الاتصال تُحفظ.
    cdn.odd.clear();
    expect(await c.ready(_ayah(0)), startsWith(dir.path));
  });

  test('an ayah that trickles in does not hold the child, and is kept at last',
      () async {
    final drip = StreamController<List<int>>();
    final c = AyahAudioCache(
        baseDir: () async => dir,
        client: MockClient.streaming(
            (_, __) async => http.StreamedResponse(drip.stream, 200)),
        patience: const Duration(milliseconds: 100));
    final drops =
        Timer.periodic(const Duration(milliseconds: 10), (_) => drip.add([1]));
    await expectLater(c.ready(_ayah(1)), throwsA(isA<TimeoutException>()));
    expect(files(), isEmpty);
    // التنزيل نفسه يكمل، فتكون جاهزة في المرة التالية.
    drops.cancel();
    await drip.close();
    await c.prefetch([_ayah(1)]);
    expect(await c.hasAll([_ayah(1)]), isTrue);
  });

  test('a phone with nowhere to save plays from the link', () async {
    final none = AyahAudioCache(
        baseDir: () async => throw const FileSystemException('none'),
        client: cdn.client);
    expect(await none.ready(_ayah(1)), _ayah(1));
    await expectLater(none.prefetch([_ayah(1)]), _noRoom);
    expect(await none.hasAll([_ayah(1)]), isFalse);
    expect(cdn.asked, isEmpty);
  });

  test('a phone that fills up keeps what came before, and no half ayah',
      () async {
    final c = cache();
    await c.ready(_ayah(1));
    await IOOverrides.runWithIOOverrides(() async {
      expect(await c.ready(_ayah(2)), _ayah(2));
      await expectLater(c.prefetch([_ayah(3), _ayah(4)]), _noRoom);
    }, FullDisk());
    expect(cdn.asked, [_ayah(1), _ayah(2), _ayah(3)]);
    expect(files(), hasLength(1));
    expect(await c.prefetch([_ayah(1), _ayah(2)]), 1);
  });

  test('getting ahead downloads only what is missing', () async {
    final c = cache();
    await c.ready(_ayah(1));
    expect(await c.hasAll([_ayah(1)]), isTrue);
    expect(await c.hasAll([_ayah(1), _ayah(2)]), isFalse);
    cdn.odd[_ayah(3)] = () => http.Response('', 404);
    expect(await c.prefetch([_ayah(1), _ayah(2), _ayah(2), _ayah(3), _ayah(4)]),
        2);
    expect(cdn.asked, [_ayah(1), _ayah(2), _ayah(3), _ayah(4)]);
    expect(await c.hasAll([_ayah(1), _ayah(2), _ayah(4)]), isTrue);
    expect(await c.prefetch([_ayah(1), _ayah(2)]), 0);
  });

  test('a lost connection stops quietly and keeps nothing half-written',
      () async {
    final c = cache();
    cdn.odd[_ayah(2)] = () => throw const SocketException('offline');
    expect(await c.prefetch([_ayah(1), _ayah(2), _ayah(3)]), 1);
    expect(cdn.asked, [_ayah(1), _ayah(2)]);
    expect(files(), hasLength(1));
    // يكمل من حيث توقف.
    cdn.odd.clear();
    expect(await c.prefetch([_ayah(1), _ayah(2), _ayah(3)]), 2);
  });

  test('several at once, and it stops when told', () async {
    final c = cache();
    final all = [for (var i = 0; i < 9; i++) _ayah(i)];
    expect(await c.prefetch(all.take(6), lanes: 3), 6);
    expect(cdn.asked.toSet(), all.take(6).toSet());
    expect(cdn.asked, hasLength(6));
    var left = 2;
    expect(await c.prefetch(all, keepGoing: () => left-- > 0), 0);
    expect(cdn.asked, hasLength(6));
  });

  test('when space runs out, what was used longest ago makes room', () async {
    final c = cache(maxBytes: 40); // عشر آيات
    for (var i = 0; i < 10; i++) {
      final f = File(await c.ready(_ayah(i)));
      f.setLastModifiedSync(DateTime(2026, 1, 1 + i));
    }
    expect(files(), hasLength(10));
    await c.ready(_ayah(0)); // سُمعت الآن، فليست الأقدم
    await c.ready(_ayah(10));
    expect(await c.hasAll([_ayah(0), _ayah(10)]), isTrue);
    expect(await c.hasAll([_ayah(1)]), isFalse);
    expect(await c.hasAll([_ayah(2)]), isFalse);
    expect(await c.hasAll([for (var i = 3; i < 10; i++) _ayah(i)]), isTrue);
    // تطبيق أُعيد فتحه يعرف ما على الهاتف قبله.
    final again = cache(maxBytes: 40);
    await again.prefetch([_ayah(11), _ayah(12)]);
    expect(files().length, lessThanOrEqualTo(10));
    expect(await again.hasAll([_ayah(0), _ayah(11), _ayah(12)]), isTrue);
  });

  test('a file that will not play is downloaded again', () async {
    final c = cache();
    final f = File(await c.ready(_ayah(1)));
    await c.forget(_ayah(1));
    expect(f.existsSync(), isFalse);
    await c.forget(_ayah(1)); // محذوفة: لا شيء
    expect(await c.ready(_ayah(1)), f.path);
    expect(cdn.asked, hasLength(2));
  });
}
