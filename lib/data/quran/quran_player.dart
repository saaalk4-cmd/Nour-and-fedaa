import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../../core/feedback/one_voice.dart';
import '../../core/feedback/quiet_player.dart';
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

class AudioQuranPlayer implements QuranPlayer, LongSound {
  AudioQuranPlayer({this.cache, this.onFailed, AudioPlayer? player})
      : _player = player;

  /// تُشغَّل الآيات منه بعد تنزيلها إليه، فالتكرار لا يستهلك الإنترنت.
  final AyahAudioCache? cache;

  /// انقطعت التلاوة لأن صوت آية تعذّر، لا لأن الطفل أوقفها.
  final void Function()? onFailed;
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

  AudioPlayer get _p => _player ??= quietPlayer();

  /// إيقاف لم يؤكده الهاتف بعد. من شُغّل قبل تأكيده لا يُسمع: audioplayers يعود
  /// فيوقف ما طُلب بعده، ولا يقول.
  Future<void>? _stopping;

  @override
  Future<void> playAll(
    List<String> urls, {
    int repeatEach = 1,
    void Function(int index)? onAyah,
  }) async {
    final run = ++_run;
    _halted();
    final halt = _halt = Completer<void>();
    OneVoice.start(this);
    for (var i = 0; i < urls.length; i++) {
      for (var r = 0; r < repeatEach; r++) {
        if (run != _run) return;
        try {
          // من أوقف التلاوة لا ينتظر آيةً ما زالت تُنزَّل.
          final src = await Future.any([
            cache?.ready(urls[i]) ?? Future.value(urls[i]),
            halt.future.then((_) => ''),
          ]);
          await OneVoice.ready(halt);
          await _stopping;
          if (run != _run) return;
          // قد يصل خطأ الهاتف بعد أن نيأس من الآية، فلا ينتظره أحد.
          final done = _p.onPlayerComplete.first..ignore();
          await _start(run, urls[i], src);
          if (run != _run) return;
          onAyah?.call(i);
          // تجهز الآية التالية وهذه تُتلى، فلا يسكت القارئ بينهما.
          if (i + 1 < urls.length) cache?.ready(urls[i + 1]).ignore();
          await Future.any([done, halt.future]);
        } catch (e) {
          debugPrint('ayah audio failed: $e');
          if (run != _run) return;
          OneVoice.end(this);
          onFailed?.call();
          return;
        }
      }
    }
    if (run == _run) OneVoice.end(this);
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
  void pause() => _player?.pause().ignore();

  @override
  void resume() => _player?.resume().ignore();

  @override
  Future<void> stop() async {
    _run++;
    _halted();
    OneVoice.end(this);
    await (_stopping = _player?.stop());
  }
}
