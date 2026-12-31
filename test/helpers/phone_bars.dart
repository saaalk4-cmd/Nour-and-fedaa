import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contrast.dart';

/// شريطا الهاتف فوق صفحات التطبيق: الساعة والبطارية في أعلاها، وأزرار الرجوع
/// والرئيسية الثلاثة في أسفلها.
const phoneBars = FakeViewPadding(top: 40, bottom: 48);

/// ما يضيع من الشريطين على الصفحة المفتوحة الآن. يرسمهما أندرويد لا التطبيق، ولا
/// يعرف ما تحتهما: بيضاء، أو سوداء شفافيتها 60%، كما يطلب التطبيق منه.
Future<Set<String>> lostBars(WidgetTester t, String at) async {
  // تحت نافذة مفتوحة تُظلَّل الصفحة عمدًا، ويبقى الشريطان كما كانا. إلا ورقة تطلع من
  // أسفل الشاشة: الأزرار فوقها هي.
  final shaded = find
      .byWidgetPredicate((w) => w is ModalBarrier && (w.color?.a ?? 0) > 0.05)
      .evaluate()
      .isNotEmpty;
  final sheet = find.byType(BottomSheet).evaluate().isNotEmpty;
  if (shaded && !sheet) return {};
  final style = SystemChrome.latestStyle ?? const SystemUiOverlayStyle();
  final page = await photo(t);
  final size = t.view.physicalSize;
  final dots = page.width / size.width;

  /// كم من [from] إلى [to] لا تُرى عليه أيقونات [icons]، والشريط نفسه [bar].
  double lost(Rect area, Brightness? icons, Color bar) {
    var all = 0, faint = 0;
    for (var y = area.top + 2; y < area.bottom; y += 6) {
      for (var x = area.left + 2; x < area.right; x += 6) {
        final behind = Color.alphaBlend(
            bar, page[(y * dots).floor() * page.width + (x * dots).floor()]);
        final icon = icons == Brightness.dark
            ? Color.alphaBlend(const Color(0x99000000), behind)
            : Colors.white;
        all++;
        if (contrast(icon, behind) < 3) faint++;
      }
    }
    return faint / all;
  }

  final third = size.width / 3, foot = size.height - phoneBars.bottom;
  return {
    for (final (what, area) in [
      ('ساعة الهاتف', Rect.fromLTWH(0, 0, third, phoneBars.top)),
      ('بطاريته', Rect.fromLTWH(2 * third, 0, third, phoneBars.top)),
    ])
      if (!shaded)
        if (lost(area, style.statusBarIconBrightness,
                style.statusBarColor ?? const Color(0x40000000))
            case final x when x > 0.1)
          '$at: $what تضيع على ${(x * 100).round()}% من مكانها',
    if (lost(
            Rect.fromLTRB(
                size.width / 8, foot, size.width * 7 / 8, size.height),
            style.systemNavigationBarIconBrightness,
            style.systemNavigationBarColor ?? Colors.black)
        case final x when x > 0.1)
      '$at: أزرار الهاتف تضيع على ${(x * 100).round()}% من مكانها',
  };
}
