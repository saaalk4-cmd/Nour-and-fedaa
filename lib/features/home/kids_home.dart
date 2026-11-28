import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import 'home_shared.dart';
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
      bottomNavigationBar: const HomeTabs(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          children: [
            Row(
              children: [
                const BrandMark(width: 66),
                const SizedBox(width: 10),
                _StarChip(stars: child.stars),
                const Spacer(),
                const ParentLockButton(color: AppColors.cream),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'السلام عليكم يا ${child.nickname}',
              style: const TextStyle(
                color: AppColors.cream,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            const _TodaySessionCard(),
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
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.15,
              children: [
                for (final s in open)
                  SectionCard(
                    emoji: s.emoji,
                    title: s.title,
                    color: AppColors.cream,
                    titleSize: 18,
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
                          height: 110,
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
    );
  }
}

class _StarChip extends StatelessWidget {
  const _StarChip({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⭐', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Text(toArabicDigits(stars),
                style: const TextStyle(
                    color: AppColors.navy, fontWeight: FontWeight.w800)),
          ],
        ),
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
    return Material(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const Text('📖', style: TextStyle(fontSize: 46)),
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
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: const Color(0xFFEBDDBE),
                      color: AppColors.gold,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.chevron_left, color: AppColors.navy, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}

/// «حصة اليوم» من منهج السنة: رقم الحصة ووحدتها ودرساها.
class _TodaySessionCard extends ConsumerWidget {
  const _TodaySessionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todaySessionProvider).valueOrNull;
    if (today == null) return const SizedBox.shrink();
    final s = today.session;
    final doneCount = s.lessons.where(today.done.contains).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: AppColors.terracotta,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          key: const Key('today_session_card'),
          borderRadius: BorderRadius.circular(26),
          onTap: () => context.push('/session/${s.n}'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Text('🗓️', style: TextStyle(fontSize: 42)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('حصة اليوم',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800)),
                      Text(
                          'الحصة ${toArabicDigits(s.n)} من ${toArabicDigits(today.total)} • ${s.unitTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 16)),
                    ],
                  ),
                ),
                for (var i = 0; i < s.lessons.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Text(i < doneCount ? '🌸' : '⚪',
                        style: const TextStyle(fontSize: 24)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
