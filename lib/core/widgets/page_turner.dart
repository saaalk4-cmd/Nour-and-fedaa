import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'system_bar.dart';
import 'tactile.dart';

/// سطر أسفل الصفحات: السابق، ورقم الصفحة، والتالي.
class PageTurner extends StatelessWidget {
  const PageTurner({
    super.key,
    required this.name,
    required this.page,
    required this.count,
    required this.label,
    required this.onGo,
    this.child,
  });

  /// أول مفاتيح الاختبار: `story` له `story_prev` و`story_counter` و`story_next`.
  final String name;
  final int page;
  final int count;
  final String label;

  /// null: الصفحة ثابتة الآن.
  final ValueChanged<int>? onGo;

  /// زر تحت رقم الصفحة، بين السابق والتالي: لا يأخذ سطرًا من الصفحة.
  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20)
            .restingOnSystemBar(context),
        child: Row(
          children: [
            _button('prev', 'السابق', Icons.arrow_back_rounded, page - 1),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    key: Key('${name}_counter'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800),
                  ),
                  if (child case final child?) child,
                ],
              ),
            ),
            _button('next', 'التالي', Icons.arrow_forward_rounded, page + 1),
          ],
        ),
      );

  Widget _button(String side, String words, IconData icon, int to) {
    final open = onGo != null && to >= 0 && to < count;
    return AnimatedOpacity(
      key: Key('${name}_$side'),
      opacity: open ? 1 : 0.3,
      duration: const Duration(milliseconds: 200),
      child: Tactile(
        color: AppColors.gold,
        radius: 30,
        padding: const EdgeInsets.all(14),
        onTap: open ? () => onGo!(to) : null,
        child:
            Icon(icon, color: AppColors.navy, size: 32, semanticLabel: words),
      ),
    );
  }
}
