import 'dart:async';
import 'dart:io';

import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_audio.dart';

/// حافظة وهمية: الآية تُنزَّل حين يأذن الاختبار، أو يتعذّر تنزيلها.
class _Cache extends Fake implements AyahAudioCache {
  final asked = <String>[];
  final forgotten = <String>[];
  final slow = <String, Completer<void>>{};
  final unsaved = <String>{};

  /// آيات لا تصل: لا إنترنت.
  final lost = <String>{};

  static String local(String url) => '/phone/${url.split('/').last}';

  @override
  Future<String> ready(String url) async {
    asked.add(url);
    await slow[url]?.future;
    if (lost.contains(url)) throw const SocketException('offline');
    return unsaved.contains(url) ? url : local(url);
  }

  @override
  Future<void> forget(String url) async => forgotten.add(url);
}

void main() {
  const urls = ['https://a/1.mp3', 'https://a/2.mp3', 'https://a/3.mp3'];
  late FakeAudio audio;
  late AudioQuranPlayer player;
  late int failures;

  setUp(() {
    failures = 0;
    audio = FakeAudio();
    player = AudioQuranPlayer(player: audio, onFailed: () => failures++);
  });

  test('ayahs follow one another, each repeated, then it completes', () async {
    final heard = <int>[];
    var ended = false;
    unawaited(player
        .playAll(urls.sublist(0, 2), repeatEach: 2, onAyah: heard.add)
        .then((_) => ended = true));
    for (var i = 0; i < 4; i++) {
      await settle();
      expect(ended, isFalse);
      audio.finish();
    }
    await settle();
    expect(heard, [0, 0, 1, 1]);
    expect(audio.played, [urls[0], urls[0], urls[1], urls[1]]);
    expect(ended, isTrue);
  });

  test('an ayah whose sound fails is not announced, and ends the recitation',
      () async {
    final heard = <int>[];
    var ended = false;
    audio.broken.add(urls[1]);
    unawaited(
        player.playAll(urls, onAyah: heard.add).then((_) => ended = true));
    await settle();
    audio.finish();
    await settle();
    expect(ended, isTrue);
    expect(heard, [0]);
    expect(audio.played, [urls[0]]);
    expect(failures, 1);
  });

  test('a sound that breaks in the middle ends the recitation too', () async {
    var ended = false;
    unawaited(player.playAll(urls).then((_) => ended = true));
    await settle();
    audio.fail();
    await settle();
    expect(ended, isTrue);
    expect(audio.played, [urls[0]]);
    expect(failures, 1);
  });

  test('a phone that reports the failure late breaks nothing', () async {
    audio.broken.add(urls[0]);
    await player.playAll(urls);
    // أندرويد يعلن خطأ الصوت بعد أن يئسنا منه. ولا أحد ينتظره الآن.
    audio.fail();
    await settle();
    expect(failures, 1);
  });

  test('stopping ends the recitation at once, and nothing plays after it',
      () async {
    var ended = false;
    unawaited(player.playAll(urls).then((_) => ended = true));
    await settle();
    expect(audio.played, [urls[0]]);
    await player.stop();
    await settle();
    // من ينتظر التلاوة يعود زره كما كان، ولا يبقى معلّقًا.
    expect(ended, isTrue);
    expect(failures, 0);
    expect(audio.stops, 1);
    audio.finish();
    await settle();
    expect(audio.played, [urls[0]]);
  });

  test('a new recitation takes over from the running one', () async {
    var first = false, second = false;
    unawaited(player.playAll(urls).then((_) => first = true));
    await settle();
    unawaited(player.playAll([urls[2]]).then((_) => second = true));
    await settle();
    expect(first, isTrue);
    expect(second, isFalse);
    audio.finish();
    await settle();
    expect(second, isTrue);
    expect(audio.played, [urls[0], urls[2]]);
  });

  group('with recitations saved on the phone', () {
    late _Cache cache;
    final local = [for (final u in urls) _Cache.local(u)];

    setUp(() {
      cache = _Cache();
      player = AudioQuranPlayer(
          cache: cache, player: audio, onFailed: () => failures++);
    });

    test('plays from the phone, and gets the next ayah ready meanwhile',
        () async {
      unawaited(player.playAll(urls, repeatEach: 2));
      await settle();
      expect(audio.played, [local[0]]);
      expect(cache.asked, [urls[0], urls[1]]);
      for (var i = 0; i < 5; i++) {
        audio.finish();
        await settle();
      }
      expect(audio.played,
          [local[0], local[0], local[1], local[1], local[2], local[2]]);
    });

    test('an ayah that cannot be saved plays from its link', () async {
      cache.unsaved.add(urls[1]);
      unawaited(player.playAll(urls));
      await settle();
      audio.finish();
      await settle();
      audio.finish();
      await settle();
      expect(audio.played, [local[0], urls[1], local[2]]);
    });

    test('without internet it says so at once, and plays what is saved',
        () async {
      cache.lost.add(urls[1]);
      final heard = <int>[];
      var ended = false;
      unawaited(
          player.playAll(urls, onAyah: heard.add).then((_) => ended = true));
      await settle();
      // تعذّر تجهيز الآية التالية وهذه تُتلى: لا يُقال شيء قبل أن يصل إليها.
      expect(audio.played, [local[0]]);
      expect(failures, 0);
      audio.finish();
      await settle();
      expect(ended, isTrue);
      expect(heard, [0]);
      expect(audio.played, [local[0]]);
      expect(failures, 1);
    });

    test('stopping an ayah that never arrives is not a failure', () async {
      cache.lost.add(urls[0]);
      final gate = cache.slow[urls[0]] = Completer<void>();
      unawaited(player.playAll(urls));
      await settle();
      await player.stop();
      gate.complete();
      await settle();
      expect(failures, 0);
    });

    test('a damaged file is dropped, and the ayah still plays', () async {
      final heard = <int>[];
      audio.broken.add(local[0]);
      unawaited(player.playAll(urls, onAyah: heard.add));
      await settle();
      expect(cache.forgotten, [urls[0]]);
      expect(audio.played, [urls[0]]);
      expect(heard, [0]);
    });

    test('stopping does not wait for an ayah still being downloaded', () async {
      final heard = <int>[];
      var ended = false;
      final gate = cache.slow[urls[0]] = Completer<void>();
      unawaited(
          player.playAll(urls, onAyah: heard.add).then((_) => ended = true));
      await settle();
      expect(audio.played, isEmpty);
      await player.stop();
      await settle();
      expect(ended, isTrue);
      gate.complete();
      await settle();
      // وصلت بعد أن أوقفها الطفل، فلا تُتلى.
      expect(audio.played, isEmpty);
      expect(heard, isEmpty);
    });

    test('a new recitation does not wait for the old one to arrive', () async {
      final gate = cache.slow[urls[0]] = Completer<void>();
      var first = false;
      unawaited(player.playAll(urls).then((_) => first = true));
      await settle();
      unawaited(player.playAll([urls[2]]));
      await settle();
      expect(first, isTrue);
      expect(audio.played, [local[2]]);
      gate.complete();
      await settle();
      expect(audio.played, [local[2]]);
    });
  });
}
