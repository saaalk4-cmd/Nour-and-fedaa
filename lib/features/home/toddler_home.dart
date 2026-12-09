import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import 'level_up_card.dart';
import '../../domain/arabic_digits.dart';
import 'daily_routine.dart';
import 'home_shared.dart';
import 'sections.dart';

/// رئيسية البراعم (2–4): بلاطات كبيرة بأيقونات وكلمات قليلة، بلا شريط تبويب.
class ToddlerHome extends StatelessWidget {
  const ToddlerHome({super.key, required this.child});

  final Child child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Stack(fit: StackFit.expand, children: [
        // رسمة المرج (Canva): الشمس وقوس قزح فوق والمرج تحت البلاطات.
        Image.asset('assets/brand/bg/toddler.webp',
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    const BrandMark(width: 70),
                    const Spacer(),
                    const ParentLockButton(),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GreetingMascot(size: 76),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                                color: AppColors.navy.withValues(alpha: 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          EmojiOrText(child.avatarEmoji, size: 30),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'أهلًا يا ${child.nickname}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // الصغار لا يقرؤون: الشمس أو القمر تقول الوقت.
                          EmojiOrText(DayPart.now.emoji, size: 26),
                        ]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // ثلاثة صفوف تتسع للمساحة المتاحة بلا قص أو تمرير.
                      const gap = 14.0;
                      final tileW = (box.maxWidth - gap) / 2;
                      final tileH = (box.maxHeight - 2 * gap) / 3;
                      return GridView.count(
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: gap,
                        crossAxisSpacing: gap,
                        childAspectRatio: tileW / tileH,
                        children: [
                          for (final t in toddlerTiles)
                            SectionCard(
                              emoji: t.emoji,
                              title: t.title,
                              color: t.color,
                              soon: t.soon,
                              iconAsset: t.iconAsset,
                              emojiSize: t.emoji.length > 2 ? 34 : 52,
                              titleSize: 22,
                              onTap: () => context.push('/section/${t.id}'),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                const DailyRoutineStrip(),
                const _TodaySessionButton(),
                const _ReviewButton(),
                _Garden(stars: child.stars),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _Garden extends StatelessWidget {
  const _Garden({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Tactile(
      tapKey: const Key('open_garden'),
      color: Colors.white,
      gradient: false,
      radius: 22,
      depth: 5,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      onTap: () => context.push('/garden'),
      child: Row(
        children: [
          const Text('حديقتي',
              style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 5; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: EmojiOrText(i < stars ? '🌟' : '🌱', size: 26),
                    ),
                  const SizedBox(width: 8),
                  Text(displayDigits(stars),
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// زر «نراجع؟» يظهر فقط حين يوجد درس مستحق للمراجعة.
class _ReviewButton extends ConsumerWidget {
  const _ReviewButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueReviewProvider).valueOrNull ?? const [];
    if (due.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        height: 64,
        child: FilledButton(
          key: const Key('review_button'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: AppColors.navy,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          ),
          onPressed: () => context.push('/lesson/${due.first}?review=1'),
          child: Semantics(
            label: 'نراجع',
            child: ExcludeSemantics(
              child: EmojiOrText('🔁', size: 32),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر «حصة اليوم»: يظهر حين يوجد منهج سنة لفئة الطفل.
class _TodaySessionButton extends ConsumerWidget {
  const _TodaySessionButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(levelUpProvider).valueOrNull != null) {
      return const LevelUpCard();
    }
    final today = ref.watch(todaySessionProvider).valueOrNull;
    if (today == null) return const SizedBox.shrink();
    final s = today.session;
    final doneCount = s.lessons.where(today.done.contains).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        height: 72,
        child: FilledButton(
          key: const Key('today_session_button'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.terracotta,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          onPressed: () => context.push('/session/${s.n}'),
          child: Semantics(
            label: 'حصة اليوم',
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('▶️', style: TextStyle(fontSize: 34)),
                  const SizedBox(width: 16),
                  for (var i = 0; i < s.lessons.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(i < doneCount ? '🌸' : '⚪',
                          style: const TextStyle(fontSize: 28)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
