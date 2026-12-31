import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
    return _GoldCard(
      key: const Key('level_up_card'),
      titleKey: const Key('level_up_title'),
      // اسم المستوى في سطر وحده، فلا ينكسر «براعم (3–4)» داخل القوس.
      title: 'أتممت مستوى\n«${up.from.label}»!',
      line: Text('المستوى التالي: «${up.to.label}»',
          key: const Key('level_up_next'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.navy, fontSize: 18)),
      buttonKey: const Key('level_up_button'),
      button: 'ابدأ المستوى الجديد',
      onPressed: () async {
        final app = ref.app;
        await app
            .read(childRepositoryProvider)
            .setCourseLevel(up.child.id, up.to);
        app
            .read(syncServiceProvider)
            ?.pushChildInBackground(up.child.id, chosen: true);
        app.invalidate(childrenProvider);
        app.invalidate(selectedChildProvider);
      },
    );
  }
}

/// كارت «أتممت المنهج كله»: مكان حصة اليوم بعد آخر حصة في آخر مستوى، ومعه ما
/// يفعله الطفل بعدها.
class CourseDoneCard extends StatelessWidget {
  const CourseDoneCard({super.key});

  @override
  Widget build(BuildContext context) => _GoldCard(
        key: const Key('course_done_card'),
        titleKey: const Key('course_done_title'),
        title: 'أتممت منهج براق كله!',
        line: const Text(
            'ما شاء الله! راجع قليلًا كل يوم حتى يثبت ما تعلّمته، وأكمل حفظ السور '
            'في «سماء حفظي». وشهادتك في لوحة ولي أمرك.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.navy, fontSize: 17, height: 1.5)),
        buttonKey: const Key('course_done_hifz'),
        button: 'سماء حفظي',
        onPressed: () => context.push('/hifz'),
        below: TextButton(
          key: const Key('course_done_map'),
          onPressed: () => context.push('/course'),
          child: const Text('أعد أي حصة من خريطة المنهج',
              style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w700)),
        ),
      );
}

/// كارت ذهبي بقبعة التخرّج: ما أتمّه الطفل، وما بعده.
class _GoldCard extends StatelessWidget {
  const _GoldCard({
    super.key,
    required this.titleKey,
    required this.title,
    required this.line,
    required this.buttonKey,
    required this.button,
    required this.onPressed,
    this.below,
  });

  final Key titleKey;
  final String title;
  final Widget line;
  final Key buttonKey;
  final String button;
  final VoidCallback onPressed;
  final Widget? below;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: EdgeInsets.fromLTRB(18, 16, 18, below == null ? 18 : 6),
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            const PopIn(child: EmojiOrText('🎓', size: 56)),
            const SizedBox(height: 6),
            Text(title,
                key: titleKey,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 24,
                    height: 1.3,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            line,
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: buttonKey,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(60),
                  backgroundColor: AppColors.navy,
                  foregroundColor: AppColors.cream,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: onPressed,
                child: Text(button,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
            if (below != null) below!,
          ],
        ),
      );
}
