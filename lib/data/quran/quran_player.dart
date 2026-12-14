import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'ayah_audio_cache.dart';

/// يتلو قائمة آيات بالترتيب، مع تكرار كل آية [repeatEach] مرة (للحفظ).
abstract class QuranPlayer {
  Future<void> playAll(
    List<String> urls, {
    int repeatEach = 1,
    void Function(int index)? onAyah,
  });
  Future<void> stop();
}

class AudioQuranPlayer implements QuranPlayer {
  AudioQuranPlayer({this.cache});

  /// إن وُجدت الآية محفوظة على الهاتف تُشغَّل منه بلا إنترنت.
  final AyahAudioCache? cache;
  AudioPlayer? _player;

  /// رقم التشغيل الحالي: كل تشغيل أو إيقاف جديد يُنهي ما قبله، فلا تتداخل
  /// تلاوتان إن بدأ الطفل التلاوة من جديد قبل أن تنتهي.
  int _run = 0;

  AudioPlayer get _p => _player ??= AudioPlayer();

  @override
  Future<void> playAll(
    List<String> urls, {
    int repeatEach = 1,
    void Function(int index)? onAyah,
  }) async {
    final run = ++_run;
    for (var i = 0; i < urls.length; i++) {
      for (var r = 0; r < repeatEach; r++) {
        if (run != _run) return;
        onAyah?.call(i);
        try {
          final done = _p.onPlayerComplete.first;
          final src = await cache?.resolve(urls[i]) ?? urls[i];
          if (run != _run) return;
          await _p.play(
              src.startsWith('http') ? UrlSource(src) : DeviceFileSource(src));
          await done;
        } catch (e) {
          debugPrint('ayah audio failed: $e');
          return;
        }
      }
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    await _player?.stop();
  }
}
