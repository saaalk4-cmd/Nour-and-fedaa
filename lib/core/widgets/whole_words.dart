import 'package:flutter/material.dart';

import 'emoji3d.dart';
import 'text_fit.dart';

/// كلام يلتفّ على سطور ولا تنكسر فيه كلمة: إن ضاق السطر عن أطول كلماته صغر كله
/// على قدّها. لا يوضع حيث يُسأل عن مقاسه قبل رسمه (`IntrinsicHeight`).
class WholeWords extends StatelessWidget {
  const WholeWords(this.text, {super.key, required this.style, this.textAlign});

  final String text;

  /// فيه حجم الخط.
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => EmojiText(text,
            textAlign: textAlign,
            style: style.copyWith(
                fontSize: sizeToFit(
                    context, text.split(RegExp(r'\s+')), style, box.maxWidth))),
      );
}
