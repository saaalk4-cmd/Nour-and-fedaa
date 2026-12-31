import 'package:flutter/material.dart';

import 'emoji_assets.g.dart';

/// مسار صورة 3D للإيموجي لو موجودة (Fluent Emoji، رخصة MIT)، وإلا null.
///
/// الصور بتخلّي الرسوم واحدة على كل الموبايلات بدل ما كل جهاز يرسم الإيموجي بشكل.
String? emojiAsset(String s) {
  final t = s.trim();
  if (t.isEmpty || t.runes.length > 8) return null;
  final key = t.runes
      .where((r) => r != 0xFE0F)
      .map((r) => r.toRadixString(16).padLeft(4, '0'))
      .join('-');
  return emojiAssets.contains(key) ? 'assets/emoji/$key.webp' : null;
}

/// رموز رسمنا مكانها هيئات الصلاة (tool/salah_figures): يسمعها من لا يرى باسم
/// الهيئة، لا باسم الرمز.
const _postures = {
  '🙌': 'التكبير',
  '🙇': 'الركوع',
  '🧎': 'السجود',
  '🧎‍♂️': 'الجلوس',
};

final _emoji = RegExp(r'\p{Extended_Pictographic}', unicode: true);

/// هل [c] (حرف واحد كما يراه القارئ) رمز مصوّر؟
bool isEmoji(String c) => _emoji.hasMatch(c);

/// أجزاء [text] بترتيبها: كلام (صورته null)، أو رمز ومعه مسار صورته.
List<(String, String?)> emojiParts(String text) {
  final parts = <(String, String?)>[];
  var words = '';
  for (final c in text.characters) {
    final picture = isEmoji(c) ? emojiAsset(c) : null;
    if (picture == null) {
      words += c;
      continue;
    }
    if (words.isNotEmpty) parts.add((words, null));
    words = '';
    parts.add((c, picture));
  }
  return [...parts, if (words.isNotEmpty) (words, null)];
}

/// رمز، أو حرف أو كلمة، أو حرف وبجانبه صورته («ز 🦒»)، في سطر واحد كبير.
class EmojiOrText extends StatelessWidget {
  const EmojiOrText(this.text, {super.key, required this.size, this.style});

  final String text;

  /// حجم الخط؛ الصورة بتاخد نفس الارتفاع تقريبًا.
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = (this.style ?? const TextStyle()).copyWith(fontSize: size);
    if (emojiAsset(text) case final picture?) {
      return Semantics(
          label: _postures[text] ?? text, child: _Picture(picture, size));
    }
    if (!text.characters.any(isEmoji)) {
      return Text(text, textAlign: TextAlign.center, style: style);
    }
    return FittedBox(
        fit: BoxFit.scaleDown, child: EmojiText(text, style: style));
  }
}

/// كلام وسطه رموز: يرسمها التطبيق بصوره لا بخط الهاتف. وقارئ الشاشة يقرأ
/// الكلام وحده.
class EmojiText extends StatelessWidget {
  const EmojiText(this.text,
      {super.key, this.style, this.textAlign, this.maxLines, this.overflow});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final size =
        style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize ?? 14;
    return Text.rich(
      TextSpan(children: [
        for (final (part, picture) in emojiParts(text))
          if (picture == null)
            TextSpan(text: part)
          else
            WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: _Picture(picture, size)),
      ]),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

/// صورة الرمز بحجم ما يرسمه خط مقاسه [size].
class _Picture extends StatelessWidget {
  const _Picture(this.asset, this.size);

  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(asset,
      width: size * 1.3,
      height: size * 1.3,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true);
}
