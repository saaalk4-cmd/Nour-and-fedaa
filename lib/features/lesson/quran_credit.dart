import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/quran/quran_source.dart';

/// مصدر النص والتلاوة تحت الآيات. على خلفية فاتحة، فيُقرأ حتى لو وقع فوق
/// رسمة الدرس (شاشة قصيرة أو آيات طويلة).
class QuranCredit extends StatelessWidget {
  const QuranCredit({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.cream.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text('$kQuranTextAttribution\n$kQuranAudioAttribution',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: AppColors.navy.withValues(alpha: 0.7))),
        ),
      );
}
