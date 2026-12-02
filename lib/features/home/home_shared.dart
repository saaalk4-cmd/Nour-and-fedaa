import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';

/// شريط التنقل السفلي لفئات الأطفال الأكبر.
class HomeTabs extends StatelessWidget {
  const HomeTabs({super.key, this.dark = true});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF16204A) : Colors.white,
        indicatorColor: AppColors.gold.withValues(alpha: 0.25),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            color: dark ? AppColors.cream : AppColors.navy,
            fontWeight: FontWeight.w700,
          ),
        ),
        iconTheme: WidgetStatePropertyAll(
          IconThemeData(color: dark ? AppColors.cream : AppColors.navy),
        ),
      ),
      child: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) {
          switch (i) {
            case 1:
              context.push('/course');
            case 2:
              context.push('/achievements');
            case 3:
              context.push('/parent');
          }
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined), label: 'الرئيسية'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined), label: 'دروسي'),
          NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined), label: 'إنجازاتي'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'حسابي'),
        ],
      ),
    );
  }
}

/// زر القفل الذي يفتح لوحة ولي الأمر.
class ParentLockButton extends StatelessWidget {
  const ParentLockButton({super.key, this.color = AppColors.navy});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'لوحة ولي الأمر',
      onPressed: () => context.push('/parent'),
      icon: Icon(Icons.lock_outline, color: color),
    );
  }
}

/// بلاطة قسم بحالتين: مفتوح أو مقفول «قريبًا».
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.color,
    required this.onTap,
    this.soon = false,
    this.textColor = AppColors.navy,
    this.emojiSize = 40,
    this.titleSize = 20,
  });

  final String emoji;
  final String title;
  final Color color;
  final VoidCallback onTap;
  final bool soon;
  final Color textColor;
  final double emojiSize;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: soon ? 0.6 : 1,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: soon
              ? () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('قريبًا إن شاء الله')),
                  )
              : onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(soon ? '🔒' : emoji,
                        style: TextStyle(fontSize: emojiSize)),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (soon)
                      Text('قريبًا إن شاء الله',
                          style: TextStyle(
                              color: textColor.withValues(alpha: 0.8),
                              fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «حصة اليوم» من منهج السنة: رقم الحصة ووحدتها ودرساها.
class TodaySessionCard extends ConsumerWidget {
  const TodaySessionCard({super.key});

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
                          maxLines: 2,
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
                IconButton(
                  key: const Key('course_map_button'),
                  tooltip: 'خريطة المنهج',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
                  onPressed: () => context.push('/course'),
                  icon: const Icon(Icons.map_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// تحدّي الأسرة: شريط واحد للأسرة كلها، بلا نصيب لكل طفل.
class FamilyChallengeCard extends ConsumerWidget {
  const FamilyChallengeCard({super.key, this.dark = false});

  final bool dark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(familyChallengeProvider).valueOrNull;
    if (c == null) return const SizedBox.shrink();
    final fg = dark ? AppColors.cream : AppColors.navy;
    final title = c.kids > 1 ? 'تحدّي الأسرة هذا الأسبوع' : 'تحدّي الأسبوع';
    final status = c.reached
        ? 'ما شاء الله! حقّقتم هدف الأسبوع'
        : '${toArabicDigits(c.done)} من ${toArabicDigits(c.goal)} حصص';
    return Container(
      key: const Key('family_challenge'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF16204A) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Text(c.reached ? '🏆' : (c.kids > 1 ? '👨‍👩‍👧' : '🎯'),
              style: const TextStyle(fontSize: 34)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: fg, fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: c.fraction,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFEBDDBE),
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(status, style: TextStyle(color: fg)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
