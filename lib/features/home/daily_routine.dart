import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/day_watch.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/lesson.dart';
import '../listening/listening_tile.dart';

/// «يومي» للبراعم: دروس الآداب المعتمدة مرتّبة على يوم الطفل من الصباح للمساء.
const dailyRoutineIds = [
  't_adab_greet', // الصباح: السلام على أهل البيت
  't_adab_food', // قبل الأكل
  't_adab_after_meal', // بعد الأكل
  't_akhlaq_tidy', // بعد اللعب: ترتيب الألعاب
  't_adab_sleep', // قبل النوم
];

/// الدروس المعتمدة فقط، بترتيب اليوم (ما لم يُعتمد بعد لا يظهر).
final dailyRoutineProvider = screenData<List<Lesson>>((ref) async {
  final out = <Lesson>[];
  final paused = ref.watch(pausedLessonsProvider);
  for (final id in dailyRoutineIds) {
    if (paused.contains(id)) continue;
    try {
      final l = await ref.watch(lessonProvider(id).future);
      if (l.contentVerified) out.add(l);
    } catch (_) {}
  }
  return out;
});

/// شريط صور يومي من الشمس إلى القمر؛ كل صورة تفتح درسها.
class DailyRoutineStrip extends ConsumerWidget {
  const DailyRoutineStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final evening = ref.watch(momentProvider).part.dark;
    final list = ref.watch(dailyRoutineProvider).valueOrNull ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: const Key('daily_routine'),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFE6A8), Color(0xFFCFC6F0)],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            const ExcludeSemantics(child: EmojiOrText('☀️', size: 22)),
            for (final (i, l) in list.indexed)
              _Circle(
                tapKey: Key('routine_$i'),
                label: l.title,
                emoji: l.icon ?? '⭐',
                onTap: () => context.push('/lesson/${l.id}'),
              ),
            // آخر اليوم «ركن الاستماع»: القمر نفسه بابه، ويتنفّس حين يحلّ المساء.
            if (watchListeningShelf(ref) == null)
              const ExcludeSemantics(child: EmojiOrText('🌙', size: 22))
            else
              _Circle(
                tapKey: const Key('routine_listen'),
                label: 'ركن الاستماع',
                emoji: '🌙',
                night: true,
                calls: evening,
                onTap: () => context.push('/listen'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({
    required this.tapKey,
    required this.label,
    required this.emoji,
    required this.onTap,
    this.night = false,
    this.calls = false,
  });

  final Key tapKey;
  final String label;
  final String emoji;
  final VoidCallback onTap;
  final bool night;

  /// يتنفّس ليلفت الطفل.
  final bool calls;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          button: true,
          label: label,
          child: InkResponse(
            key: tapKey,
            radius: 30,
            onTap: onTap,
            child: Breathing(
              amount: calls ? 0.09 : 0,
              child: Container(
                height: 52,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: night ? const Color(0xFF26346F) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: night
                          ? AppColors.gold
                          : AppColors.navy.withValues(alpha: 0.15),
                      width: 2),
                ),
                child: ExcludeSemantics(child: EmojiOrText(emoji, size: 26)),
              ),
            ),
          ),
        ),
      );
}
