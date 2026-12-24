import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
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
    final url = (source as UrlSource).url;
    if (broken.contains(url)) throw TimeoutException(url);
    played.add(url);
  }

  @override
  Future<void> stop() async => stops++;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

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
}
