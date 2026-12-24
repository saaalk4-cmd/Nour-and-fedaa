import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'one_voice.dart';
import 'quiet_player.dart';

/// أصوات التفاعل القصيرة واهتزاز خفيف: كل لمسة لها ردّ.
/// الأصوات مولّدة برمجيًا (tool/gen_sfx.py) فلا ترخيص عليها.
enum SfxSound {
  tap('sfx/tap.wav', 0.35),
  correct('sfx/correct.wav', 0.6),
  wrong('sfx/wrong.wav', 0.45),
  cheer('sfx/cheer.wav', 0.6),

  /// انتقال بين خطوات الدرس (هوووش خفيف).
  step('sfx/step.wav', 0.25),

  /// نجمة بتظهر في المكافأة.
  star('sfx/star.wav', 0.4),

  /// فرقعة بالون في «بالونات الحروف».
  pop('sfx/pop.wav', 0.55);

  const SfxSound(this.asset, this.volume);
  final String asset;
  final double volume;
}

class Sfx {
  Sfx._();

  /// يُطفأ في الاختبارات (test/flutter_test_config.dart).
  static bool silent = false;

  /// اختيار ولي الأمر (ركن الوالدين). الاهتزاز يتبعه أيضًا.
  static bool enabled = true;

  static final _players = <SfxSound, AudioPlayer>{};

  /// تُسمع مع غيرها. من يطلب الصوت على أندرويد يُسكت القارئ والراوي نهائيًا، ولا
  /// يعلم التطبيق، فينتظر الطفل نهاية لا تأتي.
  static final _mix = AudioContext(
      android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none));

  static Future<void> play(SfxSound s) async {
    if (silent || !enabled || OneVoice.away) return;
    _haptic(s);
    try {
      final p = _players[s] ??= quietPlayer()
        ..setPlayerMode(PlayerMode.lowLatency)
        ..setAudioContext(_mix)
        ..setReleaseMode(ReleaseMode.stop);
      await p.stop();
      await p.play(AssetSource(s.asset), volume: s.volume);
    } catch (e) {
      debugPrint('sfx failed: $e');
    }
  }

  static void _haptic(SfxSound s) {
    switch (s) {
      case SfxSound.tap || SfxSound.step:
        HapticFeedback.selectionClick();
      case SfxSound.correct || SfxSound.star || SfxSound.pop:
        HapticFeedback.lightImpact();
      case SfxSound.wrong:
        HapticFeedback.mediumImpact();
      case SfxSound.cheer:
        HapticFeedback.heavyImpact();
    }
  }
}
