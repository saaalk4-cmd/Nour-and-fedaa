import 'package:flutter/material.dart';

import '../../domain/read_along.dart';

/// نص يُقرأ بصوت: الكلمة التي تُنطق الآن ملوّنة، ليتابعها الطفل بعينه.
class ReadAlongText extends StatelessWidget {
  const ReadAlongText(this.text,
      {super.key,
      required this.word,
      required this.style,
      this.textAlign = TextAlign.center});

  final String text;

  /// رقم الكلمة الملوّنة في [text] (-1 = لا شيء).
  final int word;
  final TextStyle? style;
  final TextAlign textAlign;

  static const highlight =
      TextStyle(color: Color(0xFFB4470B), backgroundColor: Color(0xFFFFE7A3));

  @override
  Widget build(BuildContext context) {
    if (word < 0) {
      return Text(text, textAlign: textAlign, style: style);
    }
    final words = readAlongWords(text);
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < words.length; i++) ...[
          if (i > 0) const TextSpan(text: ' '),
          TextSpan(text: words[i], style: i == word ? highlight : null),
        ],
      ]),
      textAlign: textAlign,
      style: style,
    );
  }
}
