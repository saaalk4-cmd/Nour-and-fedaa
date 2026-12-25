import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/day_watch.dart';
import '../../core/widgets/emoji3d.dart';
import '../../domain/co_play.dart';

/// عدد دروس البراعم المكتملة في هذه الجلسة. جلسة المساء غير جلسة الصباح، ولو بقي
/// التطبيق مفتوحًا بينهما.
final toddlerSittingProvider = StateProvider<int>((ref) {
  ref.watch(momentProvider);
  return 0;
});

/// بطاقة للوالدين في نهاية درس البراعم: فكرة لعب، أو دعوة للراحة.
class CoPlayCard extends StatelessWidget {
  const CoPlayCard({super.key, required this.section, required this.calm});

  final String? section;

  /// اكتملت دروس كافية لهذه الجلسة: نقترح إنهاءها بهدوء.
  final bool calm;

  @override
  Widget build(BuildContext context) => Container(
        key: Key(calm ? 'calm_ending' : 'co_play_card'),
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: calm ? const Color(0xFFE8E4F6) : const Color(0xFFFFF3DC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: (calm ? const Color(0xFF7A6BB0) : AppColors.gold)
                  .withValues(alpha: 0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EmojiOrText(calm ? '🌙' : '👨‍👩‍👧', size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(calm ? 'وقت الراحة' : 'العب مع طفلك',
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(calm ? calmEndingTip : coPlayTip(section),
                      style: TextStyle(
                          color: AppColors.navy.withValues(alpha: 0.85),
                          fontSize: 15,
                          height: 1.55,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      );
}
