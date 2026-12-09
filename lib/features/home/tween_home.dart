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
import '../review/review_today_screen.dart';
import 'next_lesson.dart';
import 'sections.dart';
import '../../data/providers.dart';
import '../../domain/badges.dart';
import '../../domain/streak.dart';

class ChildActivity {
  const ChildActivity(
      {this.today = 0, this.streak = 0, this.badges = const {}});
  final int today;
  final int streak;
  final Set<String> badges;
}

/// نشاط الطفل المختار: دروس اليوم، الأيام المتتالية، والشارات المكتسبة.
final childActivityProvider =
    FutureProvider.autoDispose<ChildActivity>((ref) async {
  final id = ref.watch(selectedChildIdProvider);
  if (id == null) return const ChildActivity();
  final done = await ref.watch(progressRepositoryProvider).completed(id);
  final dates = [
    for (final (_, at) in done)
      if (at != null) at
  ];
  final now = DateTime.now();
  return ChildActivity(
    today: lessonsOn(dates, now),
    streak: streakDays(dates, now),
    badges: (await ref.watch(badgeRepositoryProvider).earned(id)).toSet(),
  );
});

/// رئيسية الناشئة (8–11): لوحة بهدف اليوم والتحدّيات والشارات.
class TweenHome extends StatelessWidget {
  const TweenHome({super.key, required this.child, required this.enabled});

  final Child child;
  final Map<String, bool> enabled;

  static const _dailyGoal = 3;

  @override
  Widget build(BuildContext context) {
    final visible = appSections.where((s) => enabled[s.id] ?? true).toList();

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
                  const BrandMark(width: 58),
                  const Spacer(),
                  const ParentLockButton(color: AppColors.cream),
                ],
              ),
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
                                fontSize: 17,
                                fontWeight: FontWeight.w700)),
                        Text('يا ${child.nickname}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.cream,
                                fontSize: 30,
                                height: 1.15,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        const DayGreetingLine(),
                      ],
                    ),
                  ),
                  const GreetingMascot(size: 84),
                ],
              ),
              const SizedBox(height: 12),
              const TodaySessionCard(),
              const FamilyChallengeCard(dark: true),
              Consumer(builder: (context, ref, _) {
                final a = ref.watch(childActivityProvider).valueOrNull ??
                    const ChildActivity();
                final done = a.today > _dailyGoal ? _dailyGoal : a.today;
                return Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'هدف اليوم',
                        value:
                            '${displayDigits(done)} من ${displayDigits(_dailyGoal)}',
                        leading: SizedBox(
                          width: 56,
                          height: 56,
                          child: CircularProgressIndicator(
                            value: done / _dailyGoal,
                            strokeWidth: 7,
                            backgroundColor: const Color(0x33DDAF68),
                            color: AppColors.gold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'أيام متتالية',
                        value: displayDigits(a.streak),
                        leading: const Icon3D('flame', size: 48),
                      ),
                    ),
                  ],
                );
              }),
              const SizedBox(height: 14),
              FridayChallenge.isFriday()
                  ? const FridayChallengeCard()
                  : Consumer(
                      builder: (context, ref, _) => _ChallengeCard(
                          onTap: () => openNextLesson(context, ref)),
                    ),
              const RamadanCard(),
              const ReviewTodayCard(),
              const StoriesShelf(),
              const PlayCorner(),
              const SizedBox(height: 14),
              Consumer(builder: (context, ref, _) {
                final earned =
                    ref.watch(childActivityProvider).valueOrNull?.badges ??
                        const {};
                return SizedBox(
                  height: 64,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final b in badgeDefs)
                        Tooltip(
                          message: b.title,
                          child: Container(
                            key: Key('badge_${b.id}'),
                            width: 56,
                            margin: const EdgeInsetsDirectional.only(end: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: AppColors.gold.withValues(
                                      alpha: earned.contains(b.id) ? 1 : 0.4)),
                            ),
                            alignment: Alignment.center,
                            child: Text(earned.contains(b.id) ? b.emoji : '🔒',
                                style: const TextStyle(fontSize: 22)),
                          ),
                        ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  for (final s in visible)
                    SectionCard(
                      emoji: s.emoji,
                      title: s.title,
                      color: AppColors.cream,
                      accent: s.color,
                      iconAsset: s.iconAsset,
                      soon: s.soon,
                      emojiSize: 26,
                      titleSize: 16,
                      onTap: () => context.push('/section/${s.id}'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.leading,
  });

  final String title;
  final String value;
  final Widget leading;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.w700,
                          fontSize: 15)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(value,
                        maxLines: 1,
                        style: const TextStyle(
                            color: AppColors.cream,
                            fontWeight: FontWeight.w800,
                            fontSize: 22)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

/// بطاقة تحدّي الجمعة: ثلاثة دروس اليوم، بشريط تقدّم، وشارة عند الإتمام.
class FridayChallengeCard extends ConsumerWidget {
  const FridayChallengeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a =
        ref.watch(childActivityProvider).valueOrNull ?? const ChildActivity();
    final done = a.today.clamp(0, FridayChallenge.goal);
    final won =
        a.badges.contains('friday_star') && done >= FridayChallenge.goal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Tactile(
        tapKey: const Key('friday_challenge'),
        color: const Color(0xFF2F6B55),
        onTap: () => openNextLesson(context, ref),
        child: Row(
          children: [
            const Icon3D('prayer', size: 60),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تحدّي الجمعة',
                      style: TextStyle(
                          color: AppColors.cream,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                      won
                          ? 'أحسنت! نلت شارة نجم الجمعة 🕌'
                          : 'أكمل ${displayDigits(FridayChallenge.goal)} دروس اليوم واربح شارة «نجم الجمعة»',
                      style: const TextStyle(
                          color: AppColors.cream, fontSize: 15)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: GlossyBar(
                          value: done / FridayChallenge.goal,
                          height: 12,
                          color: AppColors.gold),
                    ),
                    const SizedBox(width: 8),
                    Text(
                        '${displayDigits(done)}/${displayDigits(FridayChallenge.goal)}',
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.w800)),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tactile(
        color: AppColors.cream,
        onTap: onTap,
        child: const Row(
          children: [
            Icon3D('target', size: 60),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('تحدّي اليوم',
                      style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 2),
                  Text('أكمل درسًا واحدًا واكسب نجمة جديدة',
                      style: TextStyle(color: AppColors.navy, fontSize: 15)),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: AppColors.navy, size: 32),
          ],
        ),
      );
}
