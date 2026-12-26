import 'package:flutter/widgets.dart';

/// صفحة بطاقاتها تنتظر بياناتها: تبقى كلها مبنية ما دامت مفتوحة، ولا يُرسم منها
/// إلا ما يظهر.
///
/// القائمة المعتادة تنسى البطاقة التي خرجت من الشاشة، فتعود فارغة حين يرجع
/// الطفل إلى أعلى، ثم تطول ويقفز ما تحتها.
class SteadyList extends StatelessWidget {
  const SteadyList({super.key, this.padding, required this.children});

  final EdgeInsetsGeometry? padding;
  final List<Widget> children;

  /// أطول من أي صفحة، ولو بأكبر خط.
  static const _wholePage = ScrollCacheExtent.pixels(100000);

  @override
  Widget build(BuildContext context) => ListView(
      padding: padding, scrollCacheExtent: _wholePage, children: children);
}
