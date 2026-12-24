import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import '../../core/feedback/one_voice.dart';
import '../../core/feedback/quiet_player.dart';
import 'recitation_store.dart';

/// الميكروفون: واجهة صغيرة لتُستبدل في الاختبارات.
abstract class VoiceRecorder {
  Future<bool> hasPermission();
  Future<void> start(String path);
  Future<void> stop();
  Future<void> dispose();
}

class MicRecorder implements VoiceRecorder, LongSound {
  final _r = AudioRecorder();

  @override
  Future<bool> hasPermission() => _r.hasPermission();

  /// صوت أحادي بجودة كافية للكلام وحجم صغير (حوالي 6 كيلوبايت للثانية).
  @override
  Future<void> start(String path) async {
    OneVoice.start(this);
    try {
      await _r.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          numChannels: 1,
          sampleRate: 22050,
          bitRate: 48000,
        ),
        path: path,
      );
    } catch (_) {
      OneVoice.end(this); // الميكروفون عند تطبيق آخر مثلًا
      rethrow;
    }
  }

  /// أندرويد لا يُسمع الميكروفون لتطبيق ليس على الشاشة، فلا يُسجَّل صمت طويل.
  @override
  void pause() => _r.pause().ignore();

  @override
  void resume() => _r.resume().ignore();

  @override
  Future<void> stop() async {
    OneVoice.end(this);
    await _r.stop();
  }

  @override
  Future<void> dispose() => _r.dispose();
}

/// تشغيل تسجيل الطفل من ملف على الجهاز.
abstract class ClipPlayer {
  Future<void> play(String path);
  Future<void> stop();
}

class FileClipPlayer implements ClipPlayer, LongSound {
  FileClipPlayer({AudioPlayer? player}) : _p = player;

  AudioPlayer? _p;

  /// التسجيل الجاري: يكتمل حين ينتهي أو يُوقَف.
  Completer<void>? _clip;

  @override
  Future<void> play(String path) async {
    _end();
    final clip = _clip = Completer<void>();
    OneVoice.start(this);
    final p = _p ??= quietPlayer();
    try {
      await p.stop();
      await OneVoice.ready(clip);
      if (clip.isCompleted) return;
      final done = p.onPlayerComplete.first..ignore();
      await p.play(DeviceFileSource(path));
      await Future.any([done, clip.future]);
    } catch (e) {
      // تسجيل تالف: تعود الأزرار للطفل ليسجّل من جديد.
      debugPrint('own recording failed: $e');
    } finally {
      if (identical(_clip, clip)) _end();
    }
  }

  void _end() {
    final clip = _clip;
    if (clip == null) return;
    _clip = null;
    clip.complete();
    OneVoice.end(this);
  }

  @override
  void pause() => _p?.pause().ignore();

  @override
  void resume() => _p?.resume().ignore();

  @override
  Future<void> stop() async {
    _end();
    await _p?.stop();
  }
}

final recitationStoreProvider = Provider((_) => RecitationStore());

final voiceRecorderProvider = Provider<VoiceRecorder>((ref) {
  final r = MicRecorder();
  ref.onDispose(r.dispose);
  return r;
});

final clipPlayerProvider = Provider<ClipPlayer>((ref) {
  final p = FileClipPlayer();
  ref.onDispose(p.stop);
  return p;
});
