import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/tactile.dart';
import '../../domain/arabic_digits.dart';
import 'garden_screen.dart';

/// ركن اللعب في الرئيسية: حديقتي، لوّن، اكتب الحروف، ولعبة الذاكرة.
/// [stars] يُظهر نجوم الطفل على بطاقة الحديقة (للبراعم).
class PlayCorner extends StatelessWidget {
  const PlayCorner({super.key, this.stars});

  final int? stars;

  @override
  Widget build(BuildContext context) {
    final garden = _PlayCard(
      tapKey: const Key('open_garden'),
      color: const Color(0xFFE3F2D3),
      title: 'حديقتي',
      onTap: () => context.push('/garden'),
      background: Image.asset('assets/brand/garden/lawn.webp',
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.8),
          cacheWidth: 360,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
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
    );
    final coloring = _PlayCard(
      tapKey: const Key('open_coloring'),
      color: const Color(0xFFFFF0C9),
      title: 'لوّن',
      onTap: () => context.push('/coloring'),
      background: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFFFFF7DE), Color(0xFFFFD98A)],
          ),
        ),
      ),
      art: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset('assets/brand/coloring/sample.webp',
            width: 58,
            height: 58,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) =>
                const SizedBox(width: 58, height: 58)),
      ),
    );
    final trace = _PlayCard(
      tapKey: const Key('open_trace_play'),
      color: const Color(0xFFDDEBFB),
      title: 'اكتب',
      onTap: () => context.push('/trace'),
      background: const _NotebookPaper(),
      art: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('أ ب',
              style: TextStyle(
                  color: Color(0xFF3B8BDB),
                  fontSize: 38,
                  height: 1.1,
                  fontWeight: FontWeight.w800)),
          SizedBox(width: 4),
          Text('✏️', style: TextStyle(fontSize: 30)),
        ],
      ),
    );
    final memory = _PlayCard(
      tapKey: const Key('open_memory'),
      color: const Color(0xFFEDE6FA),
      title: 'الذاكرة',
      onTap: () => context.push('/memory'),
      background: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFFF6F1FE), Color(0xFFCDBDF2)],
          ),
        ),
      ),
      art: const _MemoryPeek(),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: garden),
              const SizedBox(width: 12),
              Expanded(child: coloring),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: trace),
              const SizedBox(width: 12),
              Expanded(child: memory),
            ],
          ),
        ],
      ),
    );
  }
}

/// ورقة دفتر بسطور زرقاء خفيفة خلف «اكتب».
class _NotebookPaper extends StatelessWidget {
  const _NotebookPaper();

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < 4; i++)
              Container(height: 1.5, color: const Color(0xFFCFE0F7)),
          ],
        ),
      );
}

/// بطاقتان من لعبة الذاكرة: واحدة مقلوبة وواحدة مكشوفة.
class _MemoryPeek extends StatelessWidget {
  const _MemoryPeek();

  @override
  Widget build(BuildContext context) {
    Widget card(Widget child, Color color, Color border) => Container(
          width: 40,
          height: 50,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: border, width: 2),
          ),
          child: child,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: -0.12,
          child: card(
              Image.asset('assets/brand/mark_gold.png',
                  fit: BoxFit.contain,
                  cacheWidth: 120,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              AppColors.navy,
              AppColors.gold),
        ),
        const SizedBox(width: 4),
        Transform.rotate(
          angle: 0.12,
          child: card(
              Image.asset('assets/brand/garden/apple.webp',
                  fit: BoxFit.contain,
                  cacheWidth: 120,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              Colors.white,
              const Color(0xFFCDBDF2)),
        ),
      ],
    );
  }
}

class _PlayCard extends StatelessWidget {
  const _PlayCard({
    required this.tapKey,
    required this.color,
    required this.title,
    required this.art,
    required this.onTap,
    required this.background,
  });

  final Key tapKey;
  final Color color;
  final String title;
  final Widget art;
  final VoidCallback onTap;

  /// لوحة خلف الرسمة (مرج الحديقة، ورق التلوين).
  final Widget background;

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
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // يصغر ليناسب الهواتف الصغيرة والخط الكبير.
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 68,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      background,
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: Center(
                            child:
                                FittedBox(fit: BoxFit.scaleDown, child: art)),
                      ),
                    ],
                  ),
                ),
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
