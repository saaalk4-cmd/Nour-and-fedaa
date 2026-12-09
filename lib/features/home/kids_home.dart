import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/models/child.dart';
import '../../domain/friday.dart';
import '../../domain/arabic_digits.dart';
import 'home_shared.dart';
import 'play_corner.dart';
import '../stories/story_screens.dart';
import '../ramadan/ramadan_screen.dart';
import 'tween_home.dart';
import 'next_lesson.dart';
import 'sections.dart';

/// رئيسية الأطفال (5–7): بطاقات ملوّنة وقصص، شريط تبويب، عدّاد نجوم.
class KidsHome extends StatelessWidget {
  const KidsHome({super.key, required this.child, required this.enabled});

  final Child child;
  final Map<String, bool> enabled;

  @override
  Widget build(BuildContext context) {
    final visible = appSections.where((s) => enabled[s.id] ?? true).toList();
    final open = visible.where((s) => !s.soon).toList();
    final soon = visible.where((s) => s.soon).toList();

    return Scaffold(
      backgroundColor: AppColors.navy,
      extendBody: true,
      bottomNavigationBar: const HomeTabs(),
      body: NightSky(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              Row(
                children: [
                  const BrandMark(width: 62),
                  const SizedBox(width: 10),
                  _StarChip(stars: child.stars),
                  const Spacer(),
                  const ParentLockButton(color: AppColors.cream),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('السلام عليكم',
                            style: TextStyle(
                                color: AppColors.gold.withValues(alpha: 0.95),
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        Text(
                          'يا ${child.nickname} 👋',
                          style: const TextStyle(
                            color: AppColors.cream,
                            fontSize: 32,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const DayGreetingLine(),
                      ],
                    ),
                  ),
                  const GreetingMascot(size: 104),
                ],
              ),
              const SizedBox(height: 14),
              const TodaySessionCard(),
              if (FridayChallenge.isFriday()) const FridayChallengeCard(),
              const RamadanCard(),
              const StoriesShelf(),
              Consumer(
                builder: (context, ref, _) {
                  final next = ref.watch(nextLessonProvider).valueOrNull;
                  return _ContinueCard(
                    title: next == null || next.done == 0
                        ? 'ابدأ أول درس'
                        : next.lesson == null
                            ? 'أحسنت! أكملت كل الدروس'
                            : 'أكمل: ${next.lesson!.title}',
                    progress: next?.fraction ?? 0,
                    onTap: () => openNextLesson(context, ref),
                  );
                },
              ),
              const PlayCorner(),
              const SizedBox(height: 16),
              const FamilyChallengeCard(dark: true),
              const _SectionsTitle('عالمي'),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.25,
                children: [
                  for (final s in open)
                    SectionCard(
                      emoji: s.emoji,
                      title: s.title,
                      color: AppColors.cream,
                      accent: s.color,
                      iconAsset: s.iconAsset,
                      emojiSize: 34,
                      titleSize: 19,
                      onTap: () => context.push('/section/${s.id}'),
                    ),
                ],
              ),
              if (soon.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final s in soon)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(end: 10),
                          child: SizedBox(
                            height: 116,
                            child: SectionCard(
                              emoji: s.emoji,
                              title: s.title,
                              color: AppColors.cream,
                              soon: true,
                              emojiSize: 28,
                              titleSize: 17,
                              onTap: () {},
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionsTitle extends StatelessWidget {
  const _SectionsTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Text(text,
              style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
                height: 2,
                decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                  AppColors.gold.withValues(alpha: 0.6),
                  AppColors.gold.withValues(alpha: 0),
                ]))),
          ),
        ],
      );
}

class _StarChip extends StatelessWidget {
  const _StarChip({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) =>
      GlassPill(icon: '⭐', label: displayDigits(stars));
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.onTap,
    required this.title,
    required this.progress,
  });
  final VoidCallback onTap;
  final String title;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Tactile(
      color: AppColors.cream,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const IconBubble(
              color: Color(0xFF3F5F9E),
              size: 58,
              child: EmojiOrText('📖', size: 30)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    key: const Key('continue_title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                GlossyBar(
                    value: progress,
                    height: 12,
                    track: const Color(0xFFEBDDBE)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.chevron_left_rounded,
              color: AppColors.navy, size: 34),
        ],
      ),
    );
  }
}
