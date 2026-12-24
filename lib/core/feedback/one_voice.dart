import 'dart:async';

import 'package:flutter/foundation.dart';

/// من له صوت طويل: القارئ، والراوي، والميكروفون، وتسجيل الطفل حين يسمعه.
abstract interface class LongSound {
  /// يسكت في موضعه، ثم يكمل منه.
  void pause();
  void resume();

  /// ينتهي، وينتهي معه انتظار من شغّله.
  Future<void> stop();
}

/// صوت طويل واحد في كل مرة، ولا صوت لتطبيق غادره الطفل.
///
/// أندرويد يُسكت الأول حين يبدأ الثاني ولا يخبر أحدًا، فمن ينتظر نهايته ينتظر
/// إلى الأبد. ومن ضغط زر الرئيسية كان القارئ يكمل بلا زر يوقفه.
abstract final class OneVoice {
  static LongSound? _now;
  static Completer<void>? _back;

  /// صوت جارٍ، أو وقف حتى يعود الطفل: لا تنطفئ الشاشة معه (StayAwake).
  static final busy = ValueNotifier(false);

  /// التطبيق ليس على الشاشة.
  static bool get away => _back != null;

  /// قبل كل مقطع: ينتظر عودة التطبيق إلى الشاشة، أو إيقاف الصوت [halt].
  static Future<void> ready(Completer<void> halt) async {
    while (_back != null && !halt.isCompleted) {
      await Future.any([_back!.future, halt.future]);
    }
  }

  /// [voice] يبدأ الآن، فينتهي صوت غيره.
  static void start(LongSound voice) {
    final before = _now;
    _now = voice;
    busy.value = true;
    if (!identical(before, voice)) before?.stop().ignore();
  }

  static void end(LongSound voice) {
    if (!identical(_now, voice)) return;
    _now = null;
    busy.value = false;
  }

  static void hide() {
    if (away) return;
    _back = Completer();
    _now?.pause();
  }

  static void show() {
    final back = _back;
    if (back == null) return;
    _back = null;
    back.complete();
    _now?.resume();
  }
}
