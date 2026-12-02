import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/praise.dart';

/// شاشة الحصة: دروسها بلاطات كبيرة بالترتيب، وعلامة ✓ لما اكتمل.
/// بلا قراءة للبراعم: الرقم والوحدة يظهران صغيرين لولي الأمر فقط.
class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key, required this.number});

  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(sessionByNumberProvider(number));
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(backgroundColor: AppColors.cream),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('تعذّر تحميل الحصة')),
        data: (d) {
          if (d == null) return const Center(child: Text('لا توجد حصة'));
          final s = d.session;
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'الحصة ${toArabicDigits(s.n)} • ${s.unitTitle}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 24),
                for (var i = 0; i < s.lessons.length; i++)
                  _LessonTile(
                    key: Key('session_lesson_$i'),
                    lessonId: s.lessons[i],
                    done: d.done.contains(s.lessons[i]),
                    // الدرس التالي يُفتح بعد إتمام الذي قبله.
                    locked: i > 0 && !d.done.contains(s.lessons[i - 1]),
                    onTap: () async {
                      await context.push('/lesson/${s.lessons[i]}');
                      ref.invalidate(sessionByNumberProvider(number));
                      ref.invalidate(todaySessionProvider);
                      ref.invalidate(courseMapProvider);
                    },
                  ),
                if (s.isDone(d.done))
                  ConfettiBurst(
                      child: _SessionDone(
                    number: s.n,
                    hasNext: s.n < d.total,
                    textFree: d.textFree,
                    unitTitle: d.unitDone ? s.unitTitle : null,
                  )),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LessonTile extends ConsumerWidget {
  const _LessonTile({
    super.key,
    required this.lessonId,
    required this.done,
    required this.locked,
    required this.onTap,
  });

  final String lessonId;
  final bool done;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref.watch(lessonProvider(lessonId)).valueOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Bouncy(
          child: Material(
        color: done
            ? const Color(0xFFCFE8C9)
            : locked
                ? Colors.grey.shade300
                : Colors.white,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: locked ? null : onTap,
          child: SizedBox(
            height: 170,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(lesson?.icon ?? '⭐', style: const TextStyle(fontSize: 90)),
                if (lesson != null && !lesson.textFreeForChild) ...[
                  const SizedBox(width: 16),
                  Flexible(
                    child: Text(lesson.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
                const SizedBox(width: 24),
                Text(done ? '✅' : (locked ? '🔒' : '▶️'),
                    style: const TextStyle(fontSize: 48)),
              ],
            ),
          ),
        ),
      )),
    );
  }
}

/// بعد إتمام درسي الحصة: تهنئة وزر للحصة التالية.
/// للبراعم بلا نص: 🎉 وزر ▶️ فقط.
class _SessionDone extends StatelessWidget {
  const _SessionDone({
    required this.number,
    required this.hasNext,
    required this.textFree,
    this.unitTitle,
  });

  final int number;
  final bool hasNext;
  final bool textFree;

  /// اسم الوحدة إن كانت هذه آخر حصة فيها واكتملت كلها.
  final String? unitTitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('session_done'),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Mascot(size: 104, pose: MascotPose.cheer),
              PopIn(
                child: Text(unitTitle != null ? '🏅' : '🎉',
                    key: unitTitle != null ? const Key('unit_done') : null,
                    style: const TextStyle(fontSize: 64)),
              ),
            ],
          ),
          if (!textFree && unitTitle != null) ...[
            const SizedBox(height: 8),
            Text(
              'أتممت وحدة «$unitTitle» كاملة!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 24,
                  fontWeight: FontWeight.w800),
            ),
          ],
          if (!textFree) ...[
            const SizedBox(height: 8),
            Text(
              '${praiseFor('session_$number')} أتممت الحصة ${toArabicDigits(number)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 22,
                  fontWeight: FontWeight.w800),
            ),
          ],
          if (hasNext) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 64,
              child: FilledButton(
                key: const Key('next_session_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.navy,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () =>
                    context.pushReplacement('/session/${number + 1}'),
                child: textFree
                    ? const Text('▶️', style: TextStyle(fontSize: 32))
                    : const Text('الحصة التالية',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
