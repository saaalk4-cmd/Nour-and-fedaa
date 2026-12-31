import 'package:flutter/material.dart';

/// علامة براق (الباء بالنقطة المعيّنة) بالذهبي.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.width = 120});

  final double width;

  /// مكانها محفوظ قبل أن تُقرأ، فلا تدفع ما تحتها (الصورة 640×285).
  double get height => width * 285 / 640;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/mark_gold.png',
      width: width,
      height: height,
      semanticLabel: 'شعار براق',
      filterQuality: FilterQuality.medium,
    );
  }
}
