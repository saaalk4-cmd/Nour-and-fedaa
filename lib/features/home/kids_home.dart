import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/world_sky.dart';
import '../../data/models/child.dart';
import '../../domain/friday.dart';
import '../../domain/arabic_digits.dart';
import 'home_shared.dart';
import 'prayer_card.dart';
import 'play_corner.dart';
import '../stories/story_screens.dart';
import '../occasions/occasion_screens.dart';
import '../ramadan/ramadan_screen.dart';
import '../listening/listening_tile.dart';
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

    final part = DayPart.now;
    final dark = WorldSky.isDark(part);
    final ink = WorldSky.ink(part);
    return Scaffold(
      backgroundColor: WorldSky.base(part),
      extendBody: true,
      bottomNavigationBar: HomeTabs(dark: dark),
      body: WorldSky(
        part: part,
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              Row(
                children: [
                  const BrandMark(width: 62),
                  const SizedBox(width: 10),
                  GlassPill(
                      icon: '⭐', label: displayDigits(child.stars), dark: dark),
                  const Spacer(),
                  ParentLockButton(color: ink),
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
                                color: WorldSky.accent(part),
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        EmojiText(
                          'يا ${child.nickname} 👋',
                          style: TextStyle(
                            color: ink,
                            fontSize: 32,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        DayGreetingLine(color: ink),
                      ],
                    ),
                  ),
                  GreetingMascot(size: 104, part: part),
                ],
              ),
              const SizedBox(height: 14),
              const TodaySessionCard(),
              // مكانهما محفوظ حين يغيبان، فلا يُبنى ما تحتهما من جديد إن ظهرا.
              part.dark
                  ? const ListeningTile(margin: EdgeInsets.only(bottom: 14))
                  : const SizedBox.shrink(),
              FridayChallenge.isFriday()
                  ? const FridayChallengeCard()
                  : const SizedBox.shrink(),
              const RamadanCard(),
              const OccasionCard(),
              const StoriesShelf(),
              Consumer(
                builder: (context, ref, _) {
                  final next = ref.watch(nextLessonProvider).valueOrNull;
                  if (next?.nothing ?? false) return const SizedBox.shrink();
                  // دروس الأقسام غير دروس الحصص: من أتمّ حصصًا كثيرة قد لا
                  // يكون بدأها بعد، فلا يُقال له «ابدأ أول درس».
                  return Padding(
                    key: const Key('extra_lesson'),
                    padding: const EdgeInsets.only(top: 14),
                    child: _ContinueCard(
                      title: next == null
                          ? 'درس إضافي'
                          : next.lesson == null
                              ? 'أحسنت! أكملت كل الدروس الإضافية'
                              : 'درس إضافي: ${next.lesson!.title}',
                      progress: next?.fraction ?? 0,
                      onTap: () => openNextLesson(context, ref),
                    ),
                  );
                },
              ),
              const PrayerTodayCard(padding: EdgeInsets.only(top: 14)),
              const PlayCorner(),
              const SizedBox(height: 16),
              FamilyChallengeCard(dark: dark),
              _SectionsTitle('عالمي', color: ink),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.1,
                children: [
                  for (final s in open)
                    WorldTile(
                      emoji: s.emoji,
                      title: s.title,
                      color: s.tile,
                      iconAsset: s.iconAsset,
                      iconSize: 70,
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
  const _SectionsTitle(this.text, {required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Text(text,
              style: TextStyle(
                  color: color, fontSize: 22, fontWeight: FontWeight.w800)),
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
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 20,
                        height: 1.25,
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
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.navy, size: 34),
        ],
      ),
    );
  }
}
