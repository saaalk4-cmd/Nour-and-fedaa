import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/tactile.dart';
import '../lesson/lesson_backdrop.dart';

/// هيكل مشترك لشاشات التسجيل: رأس بالعلامة، عنوان، محتوى، وزر سفلي.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.title,
    required this.child,
    this.step,
    this.subtitle,
    this.canGoBack = true,
    this.dark = false,
  });

  final String title;
  final String? subtitle;

  /// مثال: «الخطوة 1 من 3».
  final String? step;
  final Widget child;
  final bool canGoBack;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.cream : AppColors.navy;
    // والكيبورد مفتوح لا يبقى من الهاتف الصغير إلا نصفه: يُطوى العنوان مع صعوده، فيرى
    // ما يكتبه.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final body = SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const BrandMark(width: 72),
                Expanded(
                  child: Text(step ?? '',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          color: fg.withValues(alpha: 0.75), fontSize: 16)),
                ),
                if (canGoBack && Navigator.of(context).canPop())
                  IconButton(
                    tooltip: 'رجوع',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.arrow_back, color: fg),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRect(
              // وهو مفتوح كله لا يُقصّ: همزته تعلو فوق سطره.
              clipBehavior: keyboard == 0 ? Clip.none : Clip.hardEdge,
              child: Align(
                heightFactor: 1 - (keyboard / 120).clamp(0, 1),
                child: Column(children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      subtitle!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: fg.withValues(alpha: 0.8), fontSize: 17),
                    ),
                  ],
                  const SizedBox(height: 20),
                ]),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: dark ? AppColors.navy : AppColors.cream,
      // الشاشات الفاتحة: تدرّج هادي بفقاعات ونجوم بدل لون سادة.
      body: dark ? body : LessonBackdrop(child: body),
    );
  }
}

/// زر رئيسي ذهبي كبير مجسّم؛ يبهت حين يكون معطّلًا.
class GoldButton extends StatelessWidget {
  const GoldButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  static const _size = 22.0;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: onPressed == null ? 0.45 : 1,
        child: Tactile(
          color: AppColors.gold,
          radius: 22,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          onTap: onPressed,
          child: SizedBox(
            // يكبر الزر بقدر ما يكبر اسمه.
            height: 30 * MediaQuery.textScalerOf(context).scale(_size) / _size,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: _size,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ),
      );
}
