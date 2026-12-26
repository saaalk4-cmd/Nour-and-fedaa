import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/steady_list.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/world_sky.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/friday.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/parent_questions.dart';
import '../../domain/skills.dart';
import 'prayer_card.dart';
import 'home_shared.dart';
import '../occasions/occasion_screens.dart';
import '../ramadan/ramadan_screen.dart';
import '../review/review_today_screen.dart';
import '../teen/goal_journal_screens.dart';
import '../listening/listening_tile.dart';
import 'tween_home.dart';
import 'next_lesson.dart';
import 'sections.dart';
import 'track_progress.dart';

/// رئيسية المراهقين (12–14): بسيطة وراقية، قوائم ونسب بلا رسوم طفولية.
class TeenHome extends StatelessWidget {
  const TeenHome(
      {super.key,
      required this.child,
      required this.enabled,
      this.ready = true});

  final Child child;
  final Map<String, bool> enabled;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final tracks =
        appSections.where((s) => !s.soon && (enabled[s.id] ?? true)).toList();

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
          child: SteadyList(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              Row(
                children: [
                  const BrandMark(width: 66),
                  const Spacer(),
                  Consumer(
                      builder: (_, ref, __) => ParentLockButton(
                          color: ink,
                          questions: ref
                                  .watch(questionBoxProvider(child.id))
                                  .valueOrNull ??
                              const QuestionBox([]))),
                ],
              ),
              const SizedBox(height: 8),
              Text('السلام عليكم يا ${child.nickname}',
                  style: TextStyle(
                      color: ink, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              DayGreetingLine(color: ink),
              const SizedBox(height: 14),
              if (ready) ...[
                const TodaySessionCard(),
                // مكانهما محفوظ حين يغيبان، فلا يُبنى ما تحتهما من جديد إن ظهرا.
                part.dark
                    ? const ListeningTile(margin: EdgeInsets.only(bottom: 14))
                    : const SizedBox.shrink(),
                const PrayerTodayCard(),
                FridayChallenge.isFriday()
                    ? const FridayChallengeCard()
                    : const SizedBox.shrink(),
                const RamadanCard(),
                const OccasionCard(),
                const ReviewTodayCard(),
                const TeenGrowthCards(),
                FamilyChallengeCard(dark: dark),
                Consumer(builder: (context, ref, _) {
                  final next = ref.watch(nextLessonProvider).valueOrNull;
                  if (next?.nothing ?? false) return const SizedBox.shrink();
                  final status = next == null
                      ? ''
                      : next.lesson?.title ?? 'أكملت كل الدروس الإضافية';
                  return _Card(
                    key: const Key('extra_lesson'),
                    onTap: () => openNextLesson(context, ref),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('درس إضافي',
                            style: TextStyle(
                                color: AppColors.navy,
                                fontSize: 22,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: next?.fraction ?? 0,
                          minHeight: 8,
                          backgroundColor: const Color(0xFFEBDDBE),
                          color: AppColors.gold,
                        ),
                        const SizedBox(height: 8),
                        Text(status,
                            key: const Key('teen_next_status'),
                            style: TextStyle(
                                color: AppColors.navy.withValues(alpha: 0.7))),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 22),
                Text('مساراتي',
                    style: TextStyle(
                        color: dark ? AppColors.gold : AppColors.navy,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Consumer(builder: (context, ref, _) {
                  final done = ref.watch(trackProgressProvider).valueOrNull;
                  return Column(
                    children: [
                      for (final t in tracks)
                        _Track(
                          key: Key('track_${t.id}'),
                          section: t,
                          done: done?[t.id],
                          dark: dark,
                          ink: ink,
                        ),
                    ],
                  );
                }),
                const SizedBox(height: 8),
                Consumer(builder: (context, ref, _) {
                  final box =
                      ref.watch(questionBoxProvider(child.id)).valueOrNull ??
                          const QuestionBox([]);
                  return _Card(
                    key: const Key('open_ask'),
                    onTap: () => context.push('/ask'),
                    child: Row(
                      children: [
                        Icon(
                            box.news == 0
                                ? Icons.chat_bubble_outline
                                : Icons.mark_chat_unread_outlined,
                            color: AppColors.navy),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('اسأل ولي أمرك',
                                  style: TextStyle(
                                      color: AppColors.navy,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800)),
                              Text(box.line,
                                  style: TextStyle(
                                      color:
                                          AppColors.navy.withValues(alpha: 0.7),
                                      fontWeight: box.news == 0
                                          ? FontWeight.w400
                                          : FontWeight.w800)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// مسار (قسم) في رئيسية المراهقين، ونسبة ما أتمّه منه.
class _Track extends StatelessWidget {
  const _Track({
    super.key,
    required this.section,
    required this.done,
    required this.dark,
    required this.ink,
  });

  final AppSection section;
  final SkillStat? done;
  final bool dark;
  final Color ink;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push('/section/${section.id}'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: dark ? null : Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 36,
                  child: section.iconAsset != null
                      ? Image.asset(section.iconAsset!,
                          height: 34, excludeFromSemantics: true)
                      : EmojiOrText(section.emoji,
                          size: 22,
                          style: const TextStyle(color: AppColors.cream)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(section.title,
                          style: TextStyle(
                              color: ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: done?.ratio ?? 0,
                        minHeight: 6,
                        backgroundColor: const Color(0x33DDAF68),
                        color: AppColors.gold,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text('${displayDigits(done?.percent ?? 0)}%',
                    key: const Key('track_percent'),
                    style: TextStyle(
                        color: dark ? AppColors.gold : const Color(0xFF9A5A1C),
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Tactile(
          color: AppColors.cream,
          radius: 22,
          depth: 5,
          padding: const EdgeInsets.all(18),
          onTap: onTap,
          child: child,
        ),
      );
}
