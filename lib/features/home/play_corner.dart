import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/tactile.dart';
import '../../domain/arabic_digits.dart';
import 'garden_screen.dart';

/// ركن اللعب في الرئيسية: حديقتي ولوّن، جنبًا إلى جنب.
/// [stars] يُظهر نجوم الطفل على بطاقة الحديقة (للبراعم).
class PlayCorner extends StatelessWidget {
  const PlayCorner({super.key, this.stars});

  final int? stars;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            Expanded(
              child: _PlayCard(
                tapKey: const Key('open_garden'),
                color: const Color(0xFFE3F2D3),
                title: 'حديقتي',
                onTap: () => context.push('/garden'),
                art: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GardenPeek(size: 52),
                    if (stars != null) ...[
                      const SizedBox(width: 6),
                      const Icon3D('star', size: 22),
                      Text(displayDigits(stars!),
                          style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 18,
                              fontWeight: FontWeight.w800)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _PlayCard(
                tapKey: const Key('open_coloring'),
                color: const Color(0xFFFFF0C9),
                title: 'لوّن',
                onTap: () => context.push('/coloring'),
                art: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset('assets/brand/coloring/sample.webp',
                      width: 58,
                      height: 58,
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) =>
                          const SizedBox(width: 58, height: 58)),
                ),
              ),
            ),
          ],
        ),
      );
}

class _PlayCard extends StatelessWidget {
  const _PlayCard({
    required this.tapKey,
    required this.color,
    required this.title,
    required this.art,
    required this.onTap,
  });

  final Key tapKey;
  final Color color;
  final String title;
  final Widget art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: title,
        button: true,
        excludeSemantics: true,
        child: Tactile(
          tapKey: tapKey,
          color: color,
          gradient: false,
          radius: 24,
          depth: 5,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // يصغر ليناسب الهواتف الصغيرة والخط الكبير.
              SizedBox(
                height: 60,
                child:
                    Center(child: FittedBox(fit: BoxFit.scaleDown, child: art)),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(title,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );
}
