import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';

/// مشغّل وهمي كالحقيقي: لا يعلن انتهاء مقطع أُوقف، ويعلن خطأ الهاتف في مجرى
/// الأحداث نفسه. والاختبار ينهي المقطع الجاري أو يعطّله.
class FakeAudio extends Fake implements AudioPlayer {
  final _events = StreamController<void>.broadcast();
  final played = <String>[];
  int stops = 0;

  /// مقاطع لا تبدأ أصلًا (ملف تالف مثلًا).
  final broken = <String>{};

  void finish() => _events.add(null);
  void fail() => _events.addError('MEDIA_ERROR_UNKNOWN');

  @override
  Stream<void> get onPlayerComplete => _events.stream;

  @override
  Future<void> play(Source source,
      {double? volume,
      double? balance,
      AudioContext? ctx,
      Duration? position,
      PlayerMode? mode}) async {
    final from = switch (source) {
      UrlSource(:final url) => url,
      DeviceFileSource(:final path) => path,
      AssetSource(:final path) => path,
      _ => throw StateError('$source'),
    };
    if (broken.contains(from)) throw TimeoutException(from);
    played.add(from);
  }

  @override
  Future<void> stop() async => stops++;
}

/// يترك ما بدأ يكمل خطوته.
Future<void> settle() => Future<void>.delayed(Duration.zero);
