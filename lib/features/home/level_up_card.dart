import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../data/providers.dart';

/// كارت «خلّصت المستوى»: يظهر مكان حصة اليوم لما الطفل يخلّص كل حصص
/// مستواه، ويودّيه للمستوى اللي بعده بضغطة.
class LevelUpCard extends ConsumerWidget {
  const LevelUpCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final up = ref.watch(levelUpProvider).valueOrNull;
    if (up == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        key: const Key('level_up_card'),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            const PopIn(child: EmojiOrText('🎓', size: 56)),
            const SizedBox(height: 6),
            Text('أتممت مستوى «${up.from.label}»!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 24,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('المستوى التالي: «${up.to.label}»',
                key: const Key('level_up_next'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.navy, fontSize: 18)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: FilledButton(
                key: const Key('level_up_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: AppColors.cream,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () async {
                  await ref
                      .read(childRepositoryProvider)
                      .setCourseLevel(up.child.id, up.to);
                  ref
                      .read(syncServiceProvider)
                      ?.pushChildInBackground(up.child.id);
                  ref.invalidate(childrenProvider);
                  ref.invalidate(selectedChildProvider);
                },
                child: const Text('ابدأ المستوى الجديد',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
