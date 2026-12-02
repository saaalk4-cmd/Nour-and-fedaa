import 'dart:async';

import 'package:buraq/core/widgets/celebration.dart';

/// إعداد مشترك لكل الاختبارات: حركة الفانوس المتكررة لا تنتهي فتعطّل pumpAndSettle.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Mascot.animate = false;
  await testMain();
}
