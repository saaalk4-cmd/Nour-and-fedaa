import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/emoji3d.dart';

/// عنوان قسم في صفحات ولي الأمر.
class ParentHeading extends StatelessWidget {
  const ParentHeading(this.icon, this.text, {super.key});

  final String icon, text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Semantics(
          header: true,
          child: EmojiText('$icon  $text',
              style: Theme.of(context).textTheme.titleLarge),
        ),
      );
}

/// بطاقة بيضاء تجمع إعدادات متقاربة.
class ParentCard extends StatelessWidget {
  const ParentCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        // Material لا Container ملوّن: حتى تظهر لمسات القوائم بداخله.
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          // كل صف في البطاقة يبدأ من حافتها، كالكلام الذي فوقه.
          child: ListTileTheme.merge(
            contentPadding: EdgeInsets.zero,
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          ),
        ),
      );
}
