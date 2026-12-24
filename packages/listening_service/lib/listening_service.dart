/// صوت «ركن الاستماع» والشاشة مطفأة.
///
/// أندرويد يُسكت تطبيقًا غادر الشاشة بعد قليل، إلا إن كانت له خدمة ظاهرة. فهذه
/// خدمة صغيرة: إشعار فيه ما يُسمع الآن، وأزراره على شاشة القفل وفي السماعة.
/// والصوت نفسه يشغّله التطبيق. وهي تطلبه من الهاتف مرة واحدة للّيلة كلها، فتقف
/// حين تأتي مكالمة، وتعود بعدها.
library;

import 'dart:async';

import 'package:flutter/services.dart';

/// ما يطلبه الهاتف من التطبيق: زر على شاشة القفل أو السماعة، أو مكالمة.
enum ListeningButton { play, pause, next, stop }

abstract interface class ListeningService {
  /// يكتب ما يُسمع الآن، ويبدأ الخدمة إن لم تكن بدأت (والتطبيق على الشاشة).
  Future<void> show({required String title, required bool playing});

  /// تنتهي الخدمة ويذهب إشعارها.
  Future<void> hide();

  Stream<ListeningButton> get buttons;
}

class AndroidListeningService implements ListeningService {
  static const _phone = MethodChannel('buraq/listening');

  @override
  Future<void> show({required String title, required bool playing}) =>
      _phone.invokeMethod<void>('show', {'title': title, 'playing': playing});

  @override
  Future<void> hide() => _phone.invokeMethod<void>('hide');

  @override
  Stream<ListeningButton> get buttons {
    late final StreamController<ListeningButton> pressed;
    pressed = StreamController(
      onListen: () => _phone.setMethodCallHandler((call) async {
        final button = ListeningButton.values.asNameMap()[call.arguments];
        if (button != null) pressed.add(button);
      }),
      onCancel: () => _phone.setMethodCallHandler(null),
    );
    return pressed.stream;
  }
}
