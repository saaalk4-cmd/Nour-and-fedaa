import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'emoji3d.dart';
import 'text_fit.dart';

/// اسم في شارة تطول له إن أخذ أكثر من سطر. (شارة فلاتر `Chip` تقيس الاسم بأوسع
/// من مكانه، فتقصّ آخر سطوره.)
class NameChip extends StatelessWidget {
  const NameChip(
    this.name, {
    super.key,
    this.emoji,
    this.icon,
    this.color = Colors.white,
    this.side = const BorderSide(color: Color(0xFFD9CDB5)),
    this.style,
    this.onTap,
  });

  final String name;
  final String? emoji;
  final IconData? icon;
  final Color color;
  final BorderSide side;
  final TextStyle? style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    // جانباها كما في شارات فلاتر: يضيقان مع الخط الكبير.
    final sides =
        lerpDouble(16, 12, (textGrowth(context) - 1).clamp(0.0, 1.0))!;
    final chip = Material(
      color: color,
      shape: shape.copyWith(side: side),
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: sides, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (emoji case final emoji?) ...[
                EmojiOrText(emoji, size: 16),
                const SizedBox(width: 6),
              ],
              if (icon case final icon?) ...[
                Icon(icon, size: 20, color: AppColors.navy),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(name,
                    style:
                        Theme.of(context).textTheme.labelLarge?.merge(style)),
              ),
            ]),
          ),
        ),
      ),
    );
    // ما يُلمس لا يقل عن 48، كما في أزرار فلاتر، وما لا يُلمس بقدر اسمه.
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          excludeFromSemantics: true,
          child: Padding(
              padding: EdgeInsets.symmetric(vertical: onTap == null ? 0 : 8),
              child: chip),
        ),
      ),
    );
  }
}
