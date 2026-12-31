import '../lesson/lesson_backdrop.dart';
import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/whole_words.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/course_session.dart';
import '../../domain/praise.dart';
import '../home/home_shared.dart';
import 'journey_lands.dart';

/// شاشة الحصة: دروسها بلاطات كبيرة بالترتيب، وعلامة ✓ لما اكتمل.
/// بلا قراءة للبراعم: الرقم والوحدة يظهران صغيرين لولي الأمر فقط.
class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key, required this.number});

  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(sessionByNumberProvider(number));
    final unit = data.valueOrNull?.session.unit;
    final night = unit != null && landForUnit(unit).night;
    return LessonBackdrop(
        section: 'prayer',
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
              // فوق سماء الأرض، وحين تمرّ الدروس تحته يغطّيها بلون السماء.
              backgroundColor: WidgetStateColor.resolveWith((bar) =>
                  (night ? AppColors.navy : AppColors.cream).withValues(
                      alpha:
                          bar.contains(WidgetState.scrolledUnder) ? 0.94 : 0)),
              animateColor: true,
              surfaceTintColor: Colors.transparent,
              foregroundColor: night ? Colors.white : AppColors.navy),
          body: data.when(
            skipLoadingOnReload: true, // يبقى الطفل حيث كان من الشاشة
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const NotRead(),
            data: (d) {
              if (d == null) return const Center(child: Text('لا توجد حصة'));
              final s = d.session;
              // أول درس لم يكتمل: هو الذي ينبض زرّه.
              final next = s.lessons.indexWhere((l) => !d.done.contains(l));
              // أسماء دروسها وصورها معها.
              return WhenReady(
                  data: [for (final l in s.lessons) lessonProvider(l)],
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      _SessionBanner(session: s),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < s.lessons.length; i++) ...[
                              if (i > 0) const _PathDots(),
                              _LessonTile(
                                key: Key('session_lesson_$i'),
                                index: i,
                                lessonId: s.lessons[i],
                                done: d.done.contains(s.lessons[i]),
                                next: i == next,
                                // الدرس التالي يُفتح بعد إتمام الذي قبله.
                                locked:
                                    i > 0 && !d.done.contains(s.lessons[i - 1]),
                                onTap: () async {
                                  await context.push('/lesson/${s.lessons[i]}');
                                  if (!context.mounted) return;
                                  ref.invalidate(
                                      sessionByNumberProvider(number));
                                  ref.invalidate(todaySessionProvider);
                                  ref.invalidate(courseMapProvider);
                                },
                              ),
                            ],
                            if (s.isDone(d.done)) ...[
                              const SizedBox(height: 20),
                              ConfettiBurst(
                                  child: _SessionDone(
                                number: s.n,
                                hasNext: s.n < d.total,
                                textFree: d.textFree,
                                unitTitle: d.unitDone ? s.unitTitle : null,
                              )),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ));
            },
          ),
        ));
  }
}

/// رأس الحصة: لوحة أرض الوحدة من رحلة براق، ورقم الحصة ووحدتها فوقها. وتطول
/// اللوحة لاسم الوحدة إن أخذ مع الخط الكبير أكثر من سطر.
class _SessionBanner extends StatelessWidget {
  const _SessionBanner({required this.session});

  final CourseSession session;

  static const _shadow = [
    Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  @override
  Widget build(BuildContext context) {
    final land = landForUnit(session.unit);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(land.asset,
                fit: BoxFit.cover,
                cacheWidth: 900,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => ColoredBox(color: land.tint)),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0),
                    Colors.black.withValues(alpha: 0.6),
                  ],
                  stops: const [0.35, 1],
                ),
              ),
            ),
          ),
          Container(
            constraints:
                const BoxConstraints(minHeight: 236, minWidth: double.infinity),
            // فوقه زر الرجوع.
            padding: EdgeInsets.fromLTRB(
                22, MediaQuery.paddingOf(context).top, 22, 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.35)),
                  ),
                  child: EmojiText('📍 ${land.name}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 4),
                Text('الحصة ${displayDigits(session.n)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        shadows: _shadow)),
                WholeWords(session.unitTitle,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        shadows: _shadow)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// نقاط بين الدرسين: طريق صغير من الأول للثاني.
class _PathDots extends StatelessWidget {
  const _PathDots();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      );
}

class _LessonTile extends ConsumerWidget {
  const _LessonTile({
    super.key,
    required this.index,
    required this.lessonId,
    required this.done,
    required this.next,
    required this.locked,
    required this.onTap,
  });

  final int index;
  final String lessonId;
  final bool done;

  /// الدرس الذي عليه الدور: زرّه ينبض.
  final bool next;
  final bool locked;
  final VoidCallback onTap;

  /// اسم الدرس كله بأكبر خط لا تنقسم به كلمة منه ولا يزيد على ثلاثة أسطر.
  /// والبطاقة تطول لما هو أطول، فلا يُقطع منه شيء.
  Widget _name(String title) => LayoutBuilder(builder: (context, box) {
        TextStyle style(double size) => TextStyle(
            color: AppColors.navy.withValues(alpha: locked ? 0.5 : 1),
            fontSize: size,
            height: 1.25,
            fontWeight: FontWeight.w800);
        bool fits(double size) =>
            title.split(' ').every(
                (w) => textWidth(context, w, style(size)) <= box.maxWidth) &&
            textHeight(context, title, style(size), box.maxWidth) <=
                3.5 * textHeight(context, 'ا', style(size), box.maxWidth);
        final size = const [23.0, 21.0, 19.0, 17.0, 16.0]
            .firstWhere(fits, orElse: () => 15);
        return Padding(
          padding: roomForMarks(context, [title], style(size), 8),
          child: WholeWords(title, style: style(size)),
        );
      });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref.watch(lessonProvider(lessonId)).valueOrNull;
    final title =
        lesson != null && !lesson.textFreeForChild ? lesson.title : null;
    // على هاتف ضيّق أو بخط كبير تصغر الصورة والزر، فيتسع المكان للعنوان.
    final tight = title != null &&
        MediaQuery.sizeOf(context).width < 340 * textGrowth(context);
    final disc = tight ? 50.0 : 64.0;
    final Widget state = done
        ? _StateDisc(
            color: AppColors.leaf,
            icon: Icons.check_rounded,
            label: 'تمّ',
            size: disc)
        : locked
            ? _StateDisc(
                color: AppColors.locked,
                icon: Icons.lock_rounded,
                label: 'مقفول',
                size: disc)
            : next
                ? Breathing(child: PlayDisc(size: disc))
                : PlayDisc(size: disc);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Tactile(
          color: done
              ? const Color(0xFFD5F0CA)
              : locked
                  ? const Color(0xFFE9E4DA)
                  : Colors.white,
          radius: 28,
          depth: 7,
          padding: EdgeInsets.zero,
          gradient: false,
          border: done ? AppColors.leaf : null,
          onTap: locked ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 150),
            child: Row(
              children: [
                const SizedBox(width: 16),
                Opacity(
                  opacity: locked ? 0.5 : 1,
                  child:
                      EmojiOrText(lesson?.icon ?? '⭐', size: tight ? 44 : 72),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: title != null ? _name(title) : const SizedBox.shrink(),
                ),
                // مسافة تمنع العنوان من ملامسة الزر وهو ينبض.
                const SizedBox(width: 10),
                state,
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
        // رقم الدرس في الحصة (لولي الأمر وللطفل الذي يعدّ).
        PositionedDirectional(
          top: -10,
          start: 14,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.navy,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(displayDigits(index + 1),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ],
    );
  }
}

/// قرص الحالة: ✓ أخضر للدرس المكتمل، وقفل رمادي لما لم يُفتح بعد.
class _StateDisc extends StatelessWidget {
  const _StateDisc(
      {required this.color,
      required this.icon,
      required this.label,
      required this.size});

  final Color color;
  final IconData icon;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 3)),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: size * 0.6),
        ),
      );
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
        gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1C2A5E), AppColors.navy]),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Mascot(size: 104, pose: MascotPose.cheer, light: 1),
              PopIn(
                child: EmojiOrText(unitTitle != null ? '🏅' : '🎉',
                    key: unitTitle != null ? const Key('unit_done') : null,
                    size: 64),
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
              '${praiseFor('session_$number')} أتممت الحصة ${displayDigits(number)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 22,
                  fontWeight: FontWeight.w800),
            ),
          ],
          if (hasNext) ...[
            const SizedBox(height: 16),
            Tactile(
              tapKey: const Key('next_session_button'),
              color: AppColors.gold,
              radius: 22,
              padding: const EdgeInsets.symmetric(vertical: 14),
              onTap: () => context.pushReplacement('/session/${number + 1}'),
              child: Center(
                child: textFree
                    ? const Icon(Icons.play_arrow_rounded,
                        color: AppColors.navy,
                        size: 40,
                        semanticLabel: 'الحصة التالية')
                    : const Text('الحصة التالية',
                        style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
