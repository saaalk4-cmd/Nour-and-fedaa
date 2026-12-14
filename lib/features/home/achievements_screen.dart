import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/world_sky.dart';
import 'garden_screen.dart';
import '../../data/providers.dart';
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
    // نفس سماء الرئيسية: الشاشة تكمّل عالم الطفل ولا تقطعه.
    final part = DayPart.now;
    final ink = WorldSky.ink(part);
    return Scaffold(
      backgroundColor: WorldSky.base(part),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: ink,
          title: const Text('إنجازاتي')),
      body: WorldSky(
        part: part,
        // العنوان في الوسط: الشمس على الجانب.
        sunX: 0.13,
        child: a.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
              child: Text('تعذّر التحميل', style: TextStyle(color: ink))),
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
                      child: _Stat(
                          icon: const Icon3D('star', size: 40),
                          value: displayDigits(a.stars),
                          label: 'نجمة',
                          color: AppColors.gold,
                          dark: true)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _Stat(
                          icon: const Icon3D('flame', size: 40),
                          value: displayDigits(a.streak),
                          label: 'أيام متتالية',
                          color: const Color(0xFFF08A3C))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _Stat(
                          icon: const Icon3D('trophy', size: 40),
                          value:
                              '${displayDigits(a.earned.length)}/${displayDigits(badgeDefs.length)}',
                          label: 'شارات',
                          color: const Color(0xFF8662CF))),
                ],
              ),
              const SizedBox(height: 16),
              Tactile(
                tapKey: const Key('open_garden'),
                color: const Color(0xFF6FB24F),
                border: Colors.white.withValues(alpha: 0.85),
                gradient: false,
                radius: 24,
                padding: EdgeInsets.zero,
                onTap: () => context.push('/garden'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: SizedBox(
                    height: 92,
                    child: Stack(fit: StackFit.expand, children: [
                      Image.asset('assets/brand/garden/lawn.webp',
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.75),
                          cacheWidth: 720,
                          excludeFromSemantics: true,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink()),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Row(children: [
                          GardenPeek(size: 46),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text('حديقتي',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    shadows: [
                                      Shadow(
                                          color: Color(0x99000000),
                                          blurRadius: 8,
                                          offset: Offset(0, 2)),
                                    ])),
                          ),
                          Icon(Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              textDirection: TextDirection.ltr),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (nothing)
                const _Card(
                  key: Key('achievements_empty'),
                  title: 'رحلتك تبدأ الآن',
                  accent: AppColors.gold,
                  child: Text('أكمل أول درس لتظهر إنجازاتك هنا',
                      style: TextStyle(color: AppColors.navy, fontSize: 16)),
                ),
              if (a.surahs.isNotEmpty)
                _Card(
                  key: const Key('achievements_quran'),
                  title: '📖 من القرآن (${displayDigits(a.surahs.length)})',
                  accent: const Color(0xFF14A08F),
                  child: _Chips(a.surahs, color: const Color(0xFFD5F1EC)),
                ),
              if (a.hadiths.isNotEmpty)
                _Card(
                  key: const Key('achievements_hadith'),
                  title:
                      '📜 أحاديث تعلّمتها (${displayDigits(a.hadiths.length)})',
                  accent: const Color(0xFFD29A3A),
                  child: _Chips(a.hadiths, color: const Color(0xFFFBEBCB)),
                ),
              if (a.units.isNotEmpty)
                _Card(
                  key: const Key('achievements_units'),
                  title: '🏅 وحدات أتممتها',
                  accent: const Color(0xFF55AE3F),
                  child: _Chips(a.units, color: const Color(0xFFDDF1D3)),
                ),
              if (a.otherLessons > 0)
                _Card(
                  title: '✏️ دروس أخرى',
                  accent: const Color(0xFF3B8BDB),
                  child: Text(
                      '${displayDigits(a.otherLessons)} درسًا في العربية والصلاة والأخلاق',
                      style:
                          const TextStyle(color: AppColors.navy, fontSize: 16)),
                ),
              _Card(
                title: 'الشارات',
                accent: const Color(0xFF8662CF),
                child: LayoutBuilder(builder: (context, c) {
                  const gap = 8.0;
                  final w = (c.maxWidth - 3 * gap) / 4;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 12,
                    children: [
                      for (final b in badgeDefs)
                        SizedBox(
                          width: w,
                          child:
                              _Medal(badge: b, earned: a.earned.contains(b.id)),
                        ),
                    ],
                  );
                }),
              ),
            ],
          )),
    );
  }
}

/// رقم كبير على بلاطة ملوّنة بحافة: نجوم، أيام، شارات.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    this.dark = false,
  });

  final Widget icon;
  final String value, label;
  final Color color;

  /// نص كحلي (على الذهبي) بدل الأبيض.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.navy : Colors.white;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [shade(color, 0.08), color]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: shade(color, 0.14), width: 1.5),
        boxShadow: [
          BoxShadow(color: shade(color, -0.18), offset: const Offset(0, 5)),
        ],
      ),
      child: Column(children: [
        icon,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: TextStyle(
                  color: fg, fontSize: 28, fontWeight: FontWeight.w800)),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// بطاقة بيضاء بشريط لون القسم فوق: تُقرأ فوق سماء النهار والليل معًا.
class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.title,
    required this.child,
    required this.accent,
  });
  final String title;
  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(22),
          border: Border(top: BorderSide(color: accent, width: 5)),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.12),
                blurRadius: 12,
                offset: const Offset(0, 5)),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class _Chips extends StatelessWidget {
  const _Chips(this.items, {required this.color});
  final List<String> items;
  final Color color;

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
              backgroundColor: color,
              side: BorderSide.none,
            ),
        ],
      );
}

/// شارة على الرفّ: ميدالية ذهبية برمزها لما يستحقها الطفل، ورمادية بقفل قبلها.
class _Medal extends StatelessWidget {
  const _Medal({required this.badge, required this.earned});

  final BadgeDef badge;
  final bool earned;

  @override
  Widget build(BuildContext context) => Semantics(
        label: earned
            ? '${badge.title}، حصلت عليها'
            : '${badge.title}، لم تُفتح بعد',
        excludeSemantics: true,
        child: Column(
          key: Key('achievement_badge_${badge.id}'),
          children: [
            Container(
              key: Key(earned
                  ? 'badge_earned_${badge.id}'
                  : 'badge_locked_${badge.id}'),
              width: 62,
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: earned
                    ? const RadialGradient(
                        center: Alignment(-0.3, -0.4),
                        colors: [Color(0xFFFFF0C2), AppColors.gold])
                    : null,
                color: earned ? null : const Color(0xFFE9E4DA),
                border: Border.all(
                    color: earned ? Colors.white : const Color(0xFFD5CEC1),
                    width: 3),
                boxShadow: earned
                    ? [
                        BoxShadow(
                            color: shade(AppColors.gold, -0.2),
                            offset: const Offset(0, 4)),
                      ]
                    : null,
              ),
              child: earned
                  ? EmojiOrText(badge.emoji, size: 28)
                  : const Icon(Icons.lock_rounded,
                      color: Color(0xFFB0A898), size: 26),
            ),
            const SizedBox(height: 4),
            Text(badge.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                    color: AppColors.navy.withValues(alpha: earned ? 1 : 0.5),
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
