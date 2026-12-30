import 'package:flutter/material.dart';

import '../../domain/badges.dart';
import '../theme/app_theme.dart';
import 'emoji3d.dart';
import 'tactile.dart';

/// شارة نالها الطفل: ميدالية ذهبية برمزها.
class BadgeMedal extends StatelessWidget {
  const BadgeMedal(this.badge, {super.key, required this.size});

  final BadgeDef badge;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
              center: Alignment(-0.3, -0.4),
              colors: [Color(0xFFFFF0C2), AppColors.gold]),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
                color: shade(AppColors.gold, -0.2), offset: const Offset(0, 4)),
          ],
        ),
        child: EmojiOrText(badge.emoji, size: size * 0.45),
      );
}
