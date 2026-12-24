import 'dart:math';

import 'package:flutter/widgets.dart';

/// هوامش تراعي أزرار الهاتف أسفل الشاشة.
///
/// التطبيق يمتد خلفها (أندرويد 15 وما بعده)، وهوامش الصفحة المكتوبة صراحةً لا
/// تحسبها، فيختفي تحتها آخر زر أو سطر. `test/system_bars_test.dart` يفتح كل
/// الشاشات ويتأكد.
extension SystemBarInsets on EdgeInsets {
  /// لصفحة تُمرَّر: آخرها يصعد كله فوق أزرار الهاتف.
  EdgeInsets clearOfSystemBar(BuildContext context) =>
      copyWith(bottom: bottom + MediaQuery.paddingOf(context).bottom);

  /// لأزرار ثابتة أسفل الشاشة: فوق أزرار الهاتف مباشرة، بلا فراغ زائد يأخذ من
  /// الصفحة.
  EdgeInsets restingOnSystemBar(BuildContext context) =>
      copyWith(bottom: max(bottom, 8 + MediaQuery.paddingOf(context).bottom));
}
