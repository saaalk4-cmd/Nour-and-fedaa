import 'package:flutter/material.dart';

import 'text_fit.dart';

/// اختيارات في شرائح، صفًا تحت صف. الشريحة بالخط المعتاد أقصر من مكان لمسها،
/// فتتباعد الصفوف وحدها، والكبيرة تملؤه: فالفراغ بينها هنا.
class ChipWrap extends StatelessWidget {
  const ChipWrap({super.key, required this.children, this.spacing = 8});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: spacing,
        runSpacing: (24 * (textGrowth(context) - 1)).clamp(0, 10).toDouble(),
        children: children,
      );
}
