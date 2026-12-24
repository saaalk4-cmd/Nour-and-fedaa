import 'package:flutter/material.dart';

/// ارتفاع [text] كما سيرسمه `Text` في هذا الموضع بعرض [width]، بخط التطبيق
/// وحجم الخط الذي اختاره صاحب الجهاز. لاختيار مقاس يتسع له المكان قبل الرسم.
double textHeight(
    BuildContext context, String text, TextStyle? style, double width) {
  final p = TextPainter(
    text: TextSpan(
        text: text, style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: width);
  final h = p.height;
  p.dispose();
  return h;
}
