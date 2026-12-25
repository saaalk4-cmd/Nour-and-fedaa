import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'celebration.dart';
import 'tactile.dart';

/// نجوم الدور الثلاث في لوحة آخر اللعبة: المكسوب يقفز واحدًا بعد الآخر، والباقي
/// باهت. وتصغر معًا إن ضاق الهاتف عنها وعن الأزرار بجانبها.
class StarsWon extends StatelessWidget {
  const StarsWon(this.stars, {super.key, this.size = 34, this.gap = 0});

  final int stars;
  final double size, gap;

  @override
  Widget build(BuildContext context) => FittedBox(
        key: const Key('stars_won'),
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var s = 1; s <= 3; s++)
              Padding(
                padding: EdgeInsetsDirectional.only(end: gap),
                child: s <= stars
                    ? PopIn(delayMs: 120 * s, child: Icon3D('star', size: size))
                    : Icon(Icons.star_rounded,
                        size: size,
                        color: AppColors.navy.withValues(alpha: 0.15)),
              ),
          ],
        ),
      );
}
