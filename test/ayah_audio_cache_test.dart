import 'dart:io';

import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('downloads once, then plays from the phone; missing stays a URL',
      () async {
    final dir = Directory.systemTemp.createTempSync('buraq_audio');
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      if (req.url.path.endsWith('404.mp3')) return http.Response('', 404);
      return http.Response.bytes([1, 2, 3, 4], 200);
    });
    final cache = AyahAudioCache(baseDir: () async => dir, client: client);
    const a = 'https://cdn.example/ayah/1.mp3';
    const missing = 'https://cdn.example/ayah/404.mp3';

    expect(await cache.resolve(a), a);
    expect(await cache.prefetch([a, a, missing]), 1);
    final local = await cache.resolve(a);
    expect(local.startsWith(dir.path), isTrue);
    expect(await File(local).readAsBytes(), [1, 2, 3, 4]);
    expect(await cache.resolve(missing), missing);

    final before = calls;
    expect(await cache.prefetch([a]), 0); // محفوظة: لا تحميل
    expect(calls, before);
  });

  test('a network failure stops quietly and keeps nothing half-written',
      () async {
    final dir = Directory.systemTemp.createTempSync('buraq_audio2');
    final cache = AyahAudioCache(
        baseDir: () async => dir,
        client:
            MockClient((_) async => throw const SocketException('offline')));
    expect(await cache.prefetch(['https://cdn.example/x.mp3']), 0);
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
  });
}
