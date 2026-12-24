import 'dart:async';

import 'package:flutter/services.dart';
import 'package:listening_service/listening_service.dart';

/// خدمة أندرويد وهمية لـ«ركن الاستماع»: تسجّل ما كُتب على شاشة القفل، وتضغط
/// أزرارها.
class FakeListeningService implements ListeningService {
  /// «▶ سورة النصر» حين تُسمع، و«⏸ سورة النصر» حين تقف، ثم «انتهى».
  final log = <String>[];

  /// هاتف يرفض الخدمة.
  bool broken = false;

  final _buttons = StreamController<ListeningButton>.broadcast();
  void press(ListeningButton b) => _buttons.add(b);

  @override
  Stream<ListeningButton> get buttons => _buttons.stream;

  @override
  Future<void> show({required String title, required bool playing}) async {
    if (broken) throw PlatformException(code: 'refused');
    log.add('${playing ? '▶' : '⏸'} $title');
  }

  @override
  Future<void> hide() async => log.add('انتهى');
}
