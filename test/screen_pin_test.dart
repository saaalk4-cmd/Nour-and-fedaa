import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screen_pin/screen_pin.dart';

/// ما يقوله التطبيق لأندرويد حين يسلّم ولي الأمر الهاتف لطفله، وما يردّ به.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('buraq/pin');
  final phone =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// أندرويد: يسأل صاحب الهاتف، ولا يبقى التطبيق وحده إلا بعد أن يوافق.
  test('the app stays alone on the screen, once the phone\'s owner agrees',
      () async {
    final asked = <String>[];
    var alone = false;
    phone.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return switch (call.method) {
        'pinned' => alone,
        'unpin' => alone = false,
        _ => null,
      };
    });
    addTearDown(() => phone.setMockMethodCallHandler(channel, null));
    final pin = AndroidScreenPin();
    await pin.pin();
    expect(await pin.pinned(), isFalse);
    alone = true;
    expect(await pin.pinned(), isTrue);
    await pin.unpin();
    expect(await pin.pinned(), isFalse);
    expect(asked, ['pin', 'pinned', 'pinned', 'unpin', 'pinned']);
  });
}
