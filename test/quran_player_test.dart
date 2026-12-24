import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:flutter_test/flutter_test.dart';

/// مشغّل وهمي كالحقيقي: لا يعلن انتهاء مقطع أُوقف، والاختبار ينهي الجاري.
class _Audio extends Fake implements AudioPlayer {
  final _done = StreamController<void>.broadcast();
  final played = <String>[];
  int stops = 0;

  /// آيات لا يصل صوتها (بلا إنترنت مثلًا).
  final broken = <String>{};

  void finish() => _done.add(null);

  @override
  Stream<void> get onPlayerComplete => _done.stream;

  @override
  Future<void> play(Source source,
      {double? volume,
      double? balance,
      AudioContext? ctx,
      Duration? position,
      PlayerMode? mode}) async {
    final url = switch (source) {
      UrlSource(:final url) => url,
      DeviceFileSource(:final path) => path,
      _ => throw StateError('$source'),
    };
    if (broken.contains(url)) throw TimeoutException(url);
    played.add(url);
  }

  @override
  Future<void> stop() async => stops++;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

/// حافظة وهمية: الآية تُنزَّل حين يأذن الاختبار، أو يتعذّر تنزيلها.
class _Cache extends Fake implements AyahAudioCache {
  final asked = <String>[];
  final forgotten = <String>[];
  final slow = <String, Completer<void>>{};
  final unsaved = <String>{};

  static String local(String url) => '/phone/${url.split('/').last}';

  @override
  Future<String> ready(String url) async {
    asked.add(url);
    await slow[url]?.future;
    return unsaved.contains(url) ? url : local(url);
  }

  @override
  Future<void> forget(String url) async => forgotten.add(url);
}

void main() {
  const urls = ['https://a/1.mp3', 'https://a/2.mp3', 'https://a/3.mp3'];
  late _Audio audio;
  late AudioQuranPlayer player;

  setUp(() {
    audio = _Audio();
    player = AudioQuranPlayer(player: audio);
  });

  test('ayahs follow one another, each repeated, then it completes', () async {
    final heard = <int>[];
    var ended = false;
    unawaited(player
        .playAll(urls.sublist(0, 2), repeatEach: 2, onAyah: heard.add)
        .then((_) => ended = true));
    for (var i = 0; i < 4; i++) {
      await _settle();
      expect(ended, isFalse);
      audio.finish();
    }
    await _settle();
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
    await _settle();
    audio.finish();
    await _settle();
    expect(ended, isTrue);
    expect(heard, [0]);
    expect(audio.played, [urls[0]]);
  });

  test('stopping ends the recitation at once, and nothing plays after it',
      () async {
    var ended = false;
    unawaited(player.playAll(urls).then((_) => ended = true));
    await _settle();
    expect(audio.played, [urls[0]]);
    await player.stop();
    await _settle();
    // من ينتظر التلاوة يعود زره كما كان، ولا يبقى معلّقًا.
    expect(ended, isTrue);
    expect(audio.stops, 1);
    audio.finish();
    await _settle();
    expect(audio.played, [urls[0]]);
  });

  test('a new recitation takes over from the running one', () async {
    var first = false, second = false;
    unawaited(player.playAll(urls).then((_) => first = true));
    await _settle();
    unawaited(player.playAll([urls[2]]).then((_) => second = true));
    await _settle();
    expect(first, isTrue);
    expect(second, isFalse);
    audio.finish();
    await _settle();
    expect(second, isTrue);
    expect(audio.played, [urls[0], urls[2]]);
  });

  group('with recitations saved on the phone', () {
    late _Cache cache;
    final local = [for (final u in urls) _Cache.local(u)];

    setUp(() {
      cache = _Cache();
      player = AudioQuranPlayer(cache: cache, player: audio);
    });

    test('plays from the phone, and gets the next ayah ready meanwhile',
        () async {
      unawaited(player.playAll(urls, repeatEach: 2));
      await _settle();
      expect(audio.played, [local[0]]);
      expect(cache.asked, [urls[0], urls[1]]);
      for (var i = 0; i < 5; i++) {
        audio.finish();
        await _settle();
      }
      expect(audio.played,
          [local[0], local[0], local[1], local[1], local[2], local[2]]);
    });

    test('an ayah that cannot be saved plays from its link', () async {
      cache.unsaved.add(urls[1]);
      unawaited(player.playAll(urls));
      await _settle();
      audio.finish();
      await _settle();
      audio.finish();
      await _settle();
      expect(audio.played, [local[0], urls[1], local[2]]);
    });

    test('a damaged file is dropped, and the ayah still plays', () async {
      final heard = <int>[];
      audio.broken.add(local[0]);
      unawaited(player.playAll(urls, onAyah: heard.add));
      await _settle();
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
      await _settle();
      expect(audio.played, isEmpty);
      await player.stop();
      await _settle();
      expect(ended, isTrue);
      gate.complete();
      await _settle();
      // وصلت بعد أن أوقفها الطفل، فلا تُتلى.
      expect(audio.played, isEmpty);
      expect(heard, isEmpty);
    });

    test('a new recitation does not wait for the old one to arrive', () async {
      final gate = cache.slow[urls[0]] = Completer<void>();
      var first = false;
      unawaited(player.playAll(urls).then((_) => first = true));
      await _settle();
      unawaited(player.playAll([urls[2]]));
      await _settle();
      expect(first, isTrue);
      expect(audio.played, [local[2]]);
      gate.complete();
      await _settle();
      expect(audio.played, [local[2]]);
    });
  });
}
