import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'tactile.dart';

/// فُتح الدرس أو القصة من حيث خرج الطفل اليوم: هذا يعيده إلى أوله. بلا كلام
/// مكتوب، فيفهمه البراعم.
class FromTheStart extends StatelessWidget {
  const FromTheStart({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: const Key('from_the_start'),
        color: Colors.white,
        radius: 20,
        depth: 3,
        padding: const EdgeInsets.all(6),
        onTap: onTap,
        child: const Icon(Icons.replay_rounded,
            color: AppColors.navy, size: 24, semanticLabel: 'ابدأ من البداية'),
      );
}
