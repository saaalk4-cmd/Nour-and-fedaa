/// تثبيت الشاشة في أندرويد: يبقى التطبيق وحده عليها، فلا يخرج منه الطفل إلى غيره.
///
/// أندرويد يسأل صاحب الهاتف في نافذة منه، ويقول له فيها كيف يلغيه بيده.
library;

import 'package:flutter/services.dart';

abstract interface class ScreenPin {
  /// يطلب التثبيت. ولا يُعرف جواب صاحب الهاتف إلا من [pinned].
  Future<void> pin();

  Future<void> unpin();

  Future<bool> pinned();
}

class AndroidScreenPin implements ScreenPin {
  static const _phone = MethodChannel('buraq/pin');

  @override
  Future<void> pin() => _phone.invokeMethod<void>('pin');

  @override
  Future<void> unpin() => _phone.invokeMethod<void>('unpin');

  @override
  Future<bool> pinned() async =>
      await _phone.invokeMethod<bool>('pinned') ?? false;
}
