import 'package:flutter/services.dart';
import 'package:screen_pin/screen_pin.dart';

/// هاتف وهمي لـ«سلّم الهاتف لطفلك»: يسأل صاحبه، ولا يبقى التطبيق وحده على الشاشة
/// إلا إن وافق ([agree]). ولا يخبر التطبيق بشيء من ذلك، كأندرويد.
class FakeScreenPin implements ScreenPin {
  /// نافذة الهاتف مفتوحة، تنتظر جواب صاحبه.
  bool asks = false;

  /// «براق» وحده على الشاشة.
  bool alone = false;

  /// هاتف لا يقبل ما يُطلب منه.
  bool refuses = false;

  void agree() {
    asks = false;
    alone = true;
  }

  @override
  Future<void> pin() async {
    if (refuses) throw PlatformException(code: 'refused');
    asks = true;
  }

  @override
  Future<void> unpin() async {
    if (refuses) throw PlatformException(code: 'refused');
    alone = false;
  }

  @override
  Future<bool> pinned() async => alone;
}
