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

/// يعرض الإيموجي صورة 3D، والنص العادي (حرف أو كلمة) زي ما هو.
class EmojiOrText extends StatelessWidget {
  const EmojiOrText(this.text, {super.key, required this.size, this.style});

  final String text;

  /// حجم الخط؛ الصورة بتاخد نفس الارتفاع تقريبًا.
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final a = emojiAsset(text);
    if (a == null) {
      return Text(text,
          textAlign: TextAlign.center,
          style: (style ?? const TextStyle()).copyWith(fontSize: size));
    }
    return Semantics(
      label: text,
      child: Image.asset(a,
          width: size * 1.3,
          height: size * 1.3,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true),
    );
  }
}
