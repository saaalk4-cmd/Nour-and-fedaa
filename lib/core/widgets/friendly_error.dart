import 'emoji3d.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// بديل لطيف للشاشة الحمراء إن تعطّل جزء من الواجهة في نسخة الإنتاج.
class FriendlyError extends StatelessWidget {
  const FriendlyError({super.key});

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: AppColors.cream,
        child: Center(
          // يحلّ محل ما تعطّل وحده، ولو كان بطاقة صغيرة: يصغر على قدّ مكانها.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 312,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmojiOrText('🌙', size: 88),
                    SizedBox(height: 12),
                    Text(
                      'حدث خطأ بسيط، ارجع للخلف وحاول مرة أخرى',
                      textAlign: TextAlign.center,
                      // كل ما يصفه الخط هنا: قد تتعطّل الصفحة كلها، فلا يبقى
                      // حول الكلام ما يأخذ منه شكله.
                      style: TextStyle(
                          fontFamily: 'Baloo',
                          decoration: TextDecoration.none,
                          color: AppColors.navy,
                          fontSize: 20,
                          height: 1.5,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// يُستدعى في main: الشاشة اللطيفة في الإنتاج، وتفاصيل الخطأ أثناء التطوير.
void installFriendlyErrors() {
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => const FriendlyError();
  }
}
