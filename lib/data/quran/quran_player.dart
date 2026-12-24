import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'ayah_audio_cache.dart';

/// يتلو قائمة آيات بالترتيب، مع تكرار كل آية [repeatEach] مرة (للحفظ).
/// يكتمل [playAll] بانتهاء التلاوة، أو حين تُوقَف أو تبدأ تلاوة غيرها، أو حين
/// يتعذّر صوت آية. يُستدعى onAyah حين يبدأ صوت الآية فعلًا، فالآية التي تعذّر
/// صوتها لا تُعلَن.
abstract class QuranPlayer {
  Future<void> playAll(
    List<String> urls, {
    int repeatEach = 1,
    void Function(int index)? onAyah,
  });
  Future<void> stop();
}

class AudioQuranPlayer implements QuranPlayer {
  AudioQuranPlayer({this.cache, AudioPlayer? player}) : _player = player;

  /// تُشغَّل الآيات منه بعد تنزيلها إليه، فالتكرار لا يستهلك الإنترنت.
  final AyahAudioCache? cache;
  AudioPlayer? _player;

  /// رقم التشغيل الحالي: كل تشغيل أو إيقاف جديد يُنهي ما قبله، فلا تتداخل
  /// تلاوتان إن بدأ الطفل التلاوة من جديد قبل أن تنتهي.
  int _run = 0;

  /// المشغّل لا يعلن انتهاء مقطع أُوقف، فهذا يُنهي انتظاره.
  Completer<void>? _halt;

  void _halted() {
    final h = _halt;
    if (h != null && !h.isCompleted) h.complete();
  }

  AudioPlayer get _p => _player ??= AudioPlayer();

  @override
  Future<void> playAll(
    List<String> urls, {
    int repeatEach = 1,
    void Function(int index)? onAyah,
  }) async {
    final run = ++_run;
    _halted();
    final halt = _halt = Completer<void>();
    for (var i = 0; i < urls.length; i++) {
      for (var r = 0; r < repeatEach; r++) {
        if (run != _run) return;
        try {
          // من أوقف التلاوة لا ينتظر آيةً ما زالت تُنزَّل.
          final src = await Future.any([
            cache?.ready(urls[i]) ?? Future.value(urls[i]),
            halt.future.then((_) => ''),
          ]);
          if (run != _run) return;
          final done = _p.onPlayerComplete.first;
          await _start(run, urls[i], src);
          if (run != _run) return;
          onAyah?.call(i);
          // تجهز الآية التالية وهذه تُتلى، فلا يسكت القارئ بينهما.
          if (i + 1 < urls.length) unawaited(cache?.ready(urls[i + 1]));
          await Future.any([done, halt.future]);
        } catch (e) {
          debugPrint('ayah audio failed: $e');
          return;
        }
      }
    }
  }

  Future<void> _start(int run, String url, String src) async {
    if (src == url) return _p.play(UrlSource(url));
    try {
      await _p.play(DeviceFileSource(src));
    } catch (_) {
      if (run != _run) return; // قطعته تلاوة جديدة، والملف سليم
      // ملف تالف: يُحذف، وتُتلى الآية من رابطها هذه المرة.
      await cache?.forget(url);
      if (run == _run) await _p.play(UrlSource(url));
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    _halted();
    await _player?.stop();
  }
}
