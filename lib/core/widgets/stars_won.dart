import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'celebration.dart';
import 'tactile.dart';

/// نجمة نالها الطفل، أو مكانها المفرغ ينتظرها.
class StarMark extends StatelessWidget {
  const StarMark(
      {super.key, required this.won, required this.size, this.empty});

  final bool won;
  final double size;

  /// لون المكان المفرغ، إن كان على لون غامق.
  final Color? empty;

  @override
  Widget build(BuildContext context) => won
      ? Icon3D('star', size: size)
      : Icon(Icons.star_outline_rounded,
          size: size, color: empty ?? AppColors.navy.withValues(alpha: 0.5));
}

/// نجوم الدور الثلاث في لوحة آخر اللعبة: المكسوب يقفز واحدًا بعد الآخر، والباقي
/// مفرغ. وتصغر معًا إن ضاق الهاتف عنها وعن الأزرار بجانبها.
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
                    ? PopIn(
                        delayMs: 120 * s,
                        child: StarMark(won: true, size: size))
                    : StarMark(won: false, size: size),
              ),
          ],
        ),
      );
}
