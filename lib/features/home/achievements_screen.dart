import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/garden.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/lesson.dart';
import '../../domain/streak.dart';

/// ما يفخر به الطفل بالكلمات لا بالأرقام فقط: السور والأحاديث والوحدات.
/// الهوية («أنا أعرف 12 سورة») أقوى من أي دافع لحظي على الاستمرار.
class Achievements {
  const Achievements({
    this.stars = 0,
    this.streak = 0,
    this.surahs = const [],
    this.hadiths = const [],
    this.units = const [],
    this.otherLessons = 0,
    this.earned = const {},
  });

  final int stars;
  final int streak;

  /// عناوين دروس القرآن والأحاديث المكتملة، بلا تكرار.
  final List<String> surahs;
  final List<String> hadiths;

  /// أسماء وحدات المنهج المكتملة.
  final List<String> units;
  final int otherLessons;
  final Set<String> earned;
}

final achievementsProvider =
    FutureProvider.autoDispose<Achievements>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return const Achievements();
  final done = await ref.watch(progressRepositoryProvider).completed(child.id);
  final lessons = ref.watch(lessonRepositoryProvider);
  final surahs = <String>{}, hadiths = <String>{};
  var other = 0;
  for (final (id, _) in done) {
    try {
      final l = await lessons.byId(id);
      final types = l.steps.map((s) => s.type).toSet();
      if (types.contains(StepType.surah)) {
        surahs.add(l.title);
      } else if (types.contains(StepType.hadith)) {
        hadiths.add(l.title);
      } else {
        other++;
      }
    } catch (_) {/* درس لم يعد موجودًا */}
  }
  final ids = {for (final (id, _) in done) id};
  final course = await ref.watch(sessionRepositoryProvider).forChild(child);
  final units = <String>[];
  final byUnit = <int, List<bool>>{};
  final titles = <int, String>{};
  for (final s in course) {
    byUnit.putIfAbsent(s.unit, () => []).add(s.isDone(ids));
    titles[s.unit] = s.unitTitle;
  }
  for (final e in byUnit.entries) {
    if (e.value.every((d) => d)) units.add(titles[e.key]!);
  }
  final dates = [
    for (final (_, at) in done)
      if (at != null) at
  ];
  return Achievements(
    stars: child.stars,
    streak: streakDays(dates, DateTime.now()),
    surahs: surahs.toList(),
    hadiths: hadiths.toList(),
    units: units,
    otherLessons: other,
    earned: (await ref.watch(badgeRepositoryProvider).earned(child.id)).toSet(),
  );
});

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(achievementsProvider);
    return Scaffold(
      backgroundColor: AppColors.navy,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.cream,
          title: const Text('إنجازاتي')),
      body: NightSky(
        child: a.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(
              child: Text('تعذّر التحميل',
                  style: TextStyle(color: AppColors.cream))),
          data: (a) => _body(context, a),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Achievements a) {
    final nothing =
        a.surahs.isEmpty && a.hadiths.isEmpty && a.otherLessons == 0;
    return SafeArea(
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 44, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                  child: Mascot(
                      size: 120, pose: MascotPose.cheer, interactive: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: _Stat('star', displayDigits(a.stars), 'نجمة')),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _Stat(
                          'flame', displayDigits(a.streak), 'أيام متتالية')),
                ],
              ),
              const SizedBox(height: 14),
              Tactile(
                tapKey: const Key('open_garden'),
                color: const Color(0xFF8CC269),
                radius: 22,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                onTap: () => context.push('/garden'),
                child: Row(children: [
                  Text(GardenState.fromStars(a.stars).plants.last.glyph,
                      style: const TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('حديقتي',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                  ),
                  const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, textDirection: TextDirection.ltr),
                ]),
              ),
              const SizedBox(height: 16),
              if (nothing)
                const _Card(
                  key: Key('achievements_empty'),
                  title: 'رحلتك تبدأ الآن',
                  child: Column(children: [
                    Text('أكمل أول درس لتظهر إنجازاتك هنا',
                        style: TextStyle(color: AppColors.cream)),
                  ]),
                ),
              if (a.surahs.isNotEmpty)
                _Card(
                  key: const Key('achievements_quran'),
                  title: '📖 من القرآن (${displayDigits(a.surahs.length)})',
                  child: _Chips(a.surahs),
                ),
              if (a.hadiths.isNotEmpty)
                _Card(
                  key: const Key('achievements_hadith'),
                  title:
                      '📜 أحاديث تعلّمتها (${displayDigits(a.hadiths.length)})',
                  child: _Chips(a.hadiths),
                ),
              if (a.units.isNotEmpty)
                _Card(
                  key: const Key('achievements_units'),
                  title: '🏅 وحدات أتممتها',
                  child: _Chips(a.units),
                ),
              if (a.otherLessons > 0)
                _Card(
                  title: '✏️ دروس أخرى',
                  child: Text(
                      '${displayDigits(a.otherLessons)} درسًا في العربية والصلاة والأخلاق',
                      style: const TextStyle(color: AppColors.cream)),
                ),
              _Card(
                title: 'الشارات',
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final b in badgeDefs)
                      Opacity(
                        opacity: a.earned.contains(b.id) ? 1 : 0.35,
                        child: Chip(
                          key: Key('achievement_badge_${b.id}'),
                          label: Text(a.earned.contains(b.id)
                              ? '${b.emoji} ${b.title}'
                              : '🔒 ${b.title}'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          )),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.emoji, this.value, this.label);
  final String emoji, value, label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [shade(AppColors.gold, 0.08), AppColors.gold]),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
                color: shade(AppColors.gold, -0.2), offset: const Offset(0, 5)),
          ],
        ),
        child: Column(children: [
          Icon3D(emoji, size: 40),
          Text(value,
              style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 28,
                  fontWeight: FontWeight.w800)),
          Text(label,
              style: const TextStyle(
                  color: AppColors.navy, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: AppColors.cream,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class _Chips extends StatelessWidget {
  const _Chips(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in items)
            Chip(
              label: Text(t,
                  style: const TextStyle(
                      color: AppColors.navy, fontWeight: FontWeight.w700)),
              backgroundColor: AppColors.cream,
              side: BorderSide.none,
            ),
        ],
      );
}
