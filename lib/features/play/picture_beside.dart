import 'package:flutter/material.dart';

/// صورة اللعبة فوق حروفها أو كلماتها، وبجانبها حين تكون المساحة عريضة قصيرة
/// (تابلت صغير بالعرض)، فلا تنزل الحروف تحت الشاشة.
class PictureBeside extends StatelessWidget {
  const PictureBeside({
    super.key,
    required this.area,
    required this.picture,
    required this.children,
    this.gap = 16,
  });

  /// المساحة المتاحة للصورة وما معها.
  final Size area;
  final Widget picture;
  final List<Widget> children;

  /// بين الصورة وما تحتها.
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (area.width > 520 && area.height < 380) {
      return Row(children: [
        picture,
        const SizedBox(width: 20),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ]);
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [picture, SizedBox(height: gap), ...children],
    );
  }
}
