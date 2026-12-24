import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_service/listening_service.dart';

/// ما يقوله التطبيق لخدمة أندرويد، وما تقوله له.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('buraq/listening');
  final phone =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> press(String what) => phone.handlePlatformMessage(channel.name,
      channel.codec.encodeMethodCall(MethodCall('press', what)), (_) {});

  test('what is heard now is written on the lock screen', () async {
    final asked = <MethodCall>[];
    phone.setMockMethodCallHandler(channel, (call) async => asked.add(call));
    addTearDown(() => phone.setMockMethodCallHandler(channel, null));
    final service = AndroidListeningService();
    await service.show(title: 'سورة النصر', playing: true);
    await service.show(title: 'سورة النصر', playing: false);
    await service.hide();
    expect([
      for (final call in asked) '${call.method} ${call.arguments}'
    ], [
      'show {title: سورة النصر, playing: true}',
      'show {title: سورة النصر, playing: false}',
      'hide null',
    ]);
  });

  test('its buttons reach whoever listens', () async {
    final service = AndroidListeningService();
    final pressed = <ListeningButton>[];
    final listening = service.buttons.listen(pressed.add);
    for (final what in ['pause', 'play', 'next', 'stop']) {
      await press(what);
    }
    // زر من نسخة أحدث لا يعرفه هذا التطبيق.
    await press('rewind');
    expect(pressed, [
      ListeningButton.pause,
      ListeningButton.play,
      ListeningButton.next,
      ListeningButton.stop,
    ]);
    // ومن دخل الركن مرة ثانية يسمعها أيضًا.
    await listening.cancel();
    service.buttons.listen(pressed.add);
    await press('stop');
    expect(pressed, hasLength(5));
  });
}
