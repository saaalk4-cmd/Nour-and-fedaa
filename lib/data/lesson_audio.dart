import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/feedback/one_voice.dart';
import '../domain/lesson.dart';

/// تشغيل صوت الدرس؛ يكتمل الـFuture عند انتهاء الصوت.
abstract class LessonAudio {
  Future<void> play(Lesson lesson);

  /// يشغّل ملف صوت من assets (مثل صوت سؤال)؛ يكتمل عند انتهائه، أو حين
  /// يُوقَف أو يبدأ مقطع غيره.
  Future<void> playAsset(String path);
  Future<void> stop();
}

/// مشغّل يعلن موضع المقطع الجاري، لتلوين الكلمة التي يقرؤها الراوي.
abstract class AudioProgress {
  /// موضع التشغيل في المقطع الجاري، يبدأ من الصفر مع كل مقطع.
  Stream<Duration> get position;
}

/// إن كان للدرس ملف صوت يُشغَّل من assets، وإلا يُحاكى بانتظار قصير (لا صوت مرخّص بعد).
class AssetLessonAudio implements LessonAudio, AudioProgress, LongSound {
  AssetLessonAudio({
    AudioPlayer? player,
    this.fallbackDuration = const Duration(seconds: 2),
  }) : _player = player;

  AudioPlayer? _player;
  final Duration fallbackDuration;

  /// للاختبارات: لا مشغّل صوت حقيقي، فيكتمل التشغيل فورًا.
  static bool silent = false;

  AudioPlayer get _p => _player ??= _narrator();

  /// يعلن الموضع كل 50 مللي ثانية: يكفي لتتلوّن الكلمة مع صوتها، والمتابعة
  /// المعتادة ترسم الشاشة مع كل لقطة (انظر quietPlayer).
  static AudioPlayer _narrator() {
    final p = AudioPlayer();
    return p
      ..positionUpdater = TimerPositionUpdater(
          getPosition: p.getCurrentPosition,
          interval: const Duration(milliseconds: 50));
  }

  @override
  Future<void> play(Lesson lesson) async {
    final path = lesson.audio;
    if (path == null) {
      await Future<void>.delayed(fallbackDuration);
      return;
    }
    await playAsset(path);
  }

  /// المقطع الجاري: يكتمل حين ينتهي، أو يُوقَف، أو يحلّ محله مقطع آخر.
  Completer<void>? _clip;

  @override
  Future<void> playAsset(String path) async {
    if (silent) return;
    _end();
    final clip = _clip = Completer<void>();
    OneVoice.start(this);
    StreamSubscription<void>? done;
    try {
      // AssetSource يتوقع المسار بلا بادئة assets/
      final rel = path.startsWith('assets/') ? path.substring(7) : path;
      await _p.stop();
      await OneVoice.ready(clip);
      if (clip.isCompleted) return;
      done = _p.onPlayerComplete.listen((_) => _end(clip), onError: (Object e) {
        debugPrint('lesson audio broke: $e');
        _end(clip);
        _p.stop().ignore();
      });
      await _p.play(AssetSource(rel));
      await clip.future;
    } catch (e) {
      // لا نترك الطفل عالقًا إن تعذّر الصوت.
      debugPrint('lesson audio failed: $e');
    } finally {
      await done?.cancel();
      _end(clip);
    }
  }

  void _end([Completer<void>? which]) {
    final c = which ?? _clip;
    if (c != null && !c.isCompleted) c.complete();
    if (c == null || !identical(_clip, c)) return;
    _clip = null;
    OneVoice.end(this);
  }

  @override
  void pause() => _player?.pause().ignore();

  @override
  void resume() => _player?.resume().ignore();

  @override
  Future<void> stop() async {
    _end();
    await _player?.stop();
  }

  @override
  Stream<Duration> get position =>
      silent ? const Stream.empty() : _p.onPositionChanged;
}

final lessonAudioProvider = Provider<LessonAudio>((ref) {
  final audio = AssetLessonAudio();
  ref.onDispose(() => audio.stop());
  return audio;
});
