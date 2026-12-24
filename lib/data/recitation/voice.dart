import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import '../../core/feedback/quiet_player.dart';
import 'recitation_store.dart';

/// الميكروفون: واجهة صغيرة لتُستبدل في الاختبارات.
abstract class VoiceRecorder {
  Future<bool> hasPermission();
  Future<void> start(String path);
  Future<void> stop();
  Future<void> dispose();
}

class MicRecorder implements VoiceRecorder {
  final _r = AudioRecorder();

  @override
  Future<bool> hasPermission() => _r.hasPermission();

  /// صوت أحادي بجودة كافية للكلام وحجم صغير (حوالي 6 كيلوبايت للثانية).
  @override
  Future<void> start(String path) => _r.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          numChannels: 1,
          sampleRate: 22050,
          bitRate: 48000,
        ),
        path: path,
      );

  @override
  Future<void> stop() async {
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

class FileClipPlayer implements ClipPlayer {
  FileClipPlayer({AudioPlayer? player}) : _p = player;

  AudioPlayer? _p;

  @override
  Future<void> play(String path) async {
    final p = _p ??= quietPlayer();
    await p.stop();
    final done = p.onPlayerComplete.first..ignore();
    try {
      await p.play(DeviceFileSource(path));
      await done;
    } catch (e) {
      // تسجيل تالف: تعود الأزرار للطفل ليسجّل من جديد.
      debugPrint('own recording failed: $e');
    }
  }

  @override
  Future<void> stop() async => _p?.stop();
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
