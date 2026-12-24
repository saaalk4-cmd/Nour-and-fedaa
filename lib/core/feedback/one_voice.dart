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

  /// يكتمل حين يعود الصوت (null = لا أحد ينتظر).
  static Completer<void>? _back;

  static bool _away = false;
  static bool _held = false;

  /// صوت جارٍ، أو وقف حتى يعود الطفل: لا تنطفئ الشاشة معه (StayAwake).
  static final busy = ValueNotifier(false);

  /// «ركن الاستماع»: يكمل والشاشة مطفأة، وتُترك الشاشة للهاتف.
  static final overnight = ValueNotifier(false)..addListener(_settle);

  /// التطبيق ليس على الشاشة.
  static bool get away => _away;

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
    _away = true;
    _settle();
  }

  static void show() {
    _away = false;
    _settle();
  }

  /// يقف الصوت في موضعه حتى [letGo]، ولو أُطفئت الشاشة وأُضيئت.
  static void hold() {
    _held = true;
    _settle();
  }

  static void letGo() {
    _held = false;
    _settle();
  }

  static void _settle() {
    final wait = _held || (_away && !overnight.value);
    if (wait == (_back != null)) return;
    if (wait) {
      _back = Completer();
      _now?.pause();
    } else {
      _back!.complete();
      _back = null;
      _now?.resume();
    }
  }
}
