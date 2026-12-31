import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/celebration.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/fill_or_scroll.dart';
import '../../core/widgets/phone_bars.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../session/journey_lands.dart';
import 'level_up_card.dart';
import 'daily_routine.dart';
import 'play_corner.dart';
import 'home_shared.dart';
import 'sections.dart';

/// رئيسية البراعم (2–4): بلاطات كبيرة بأيقونات وكلمات قليلة، بلا شريط تبويب.
/// تملأ الشاشة حين تتسع، وتُمرَّر حين تقصر: البلاطات لا تنكمش أبدًا.
class ToddlerHome extends StatelessWidget {
  const ToddlerHome({super.key, required this.child, this.ready = true});

  final Child child;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    // سماء الرسمة ومرجها: يغيب فيهما ما يُمرَّر تحت الساعة والأزرار.
    return PhoneBars(
        on: const Color(0xFF9CCB93),
        clock: const Color(0xFFFDE7D5),
        child: Scaffold(
          backgroundColor: AppColors.cream,
          body: Stack(fit: StackFit.expand, children: [
            // رسمة المرج (Canva): الشمس وقوس قزح فوق والمرج تحت البلاطات.
            Image.asset('assets/brand/bg/toddler.webp',
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            LayoutBuilder(builder: (context, box) {
              final padding = MediaQuery.paddingOf(context) +
                  const EdgeInsets.fromLTRB(20, 8, 20, 16);
              return FillOrScroll(
                key: const Key('toddler_scroll'),
                padding: padding,
                child: Column(
                  children: [
                    Row(
                      children: [
                        const BrandMark(width: 70),
                        const Spacer(),
                        const ParentLockButton(),
                      ],
                    ),
                    _Greeting(child, width: box.maxWidth - padding.horizontal),
                    const SizedBox(height: 12),
                    if (ready) ...[
                      // أهم زر للصغار فوق: حصة اليوم، وكل درس فيها زهرة تتفتّح.
                      const _TodaySessionButton(),
                      const _ReviewButton(),
                      Expanded(
                          child: _SectionTiles(
                              width: box.maxWidth - padding.horizontal)),
                      const SizedBox(height: 10),
                      const DailyRoutineStrip(),
                      PlayCorner(stars: child.stars, words: false),
                    ],
                  ],
                ),
              );
            }),
          ]),
        ));
  }
}

/// الفانوس يحيّي الطفل باسمه، ومعه الرمز الذي اختاره.
class _Greeting extends StatelessWidget {
  const _Greeting(this.child, {required this.width});

  final Child child;

  /// عرض السطر كله. (لا يقاس هنا: الشاشة تسأل عن طول ما فيها قبل أن ترسمه.)
  final double width;

  @override
  Widget build(BuildContext context) {
    final greeting = 'أهلًا يا ${child.nickname}';
    const style = TextStyle(
        color: AppColors.navy, fontSize: 28, fontWeight: FontWeight.w800);
    const mascot = 76.0, side = 16.0, avatar = 30.0, sun = 26.0;
    // ما يبقى للكلام. (وصورة الرمز أعرض من حجمه.)
    final room =
        width - mascot - 6 - 2 * side - 1.3 * avatar - 8 - 6 - 1.3 * sun;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GreetingMascot(size: mascot, part: DayPart.now),
        const SizedBox(width: 6),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: side, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              EmojiOrText(child.avatarEmoji, size: avatar),
              const SizedBox(width: 8),
              Flexible(
                child: Text(greeting,
                    textAlign: TextAlign.center,
                    style: nameStyle(context, greeting, style, room)),
              ),
              const SizedBox(width: 6),
              // الصغار لا يقرؤون: الشمس أو القمر تقول الوقت.
              EmojiOrText(DayPart.now.emoji, size: sun),
            ]),
          ),
        ),
      ],
    );
  }
}

/// أقسام البراعم الستة: صفّان في كل صف ثلاث بلاطات، فتظهر كلها مع ركن اللعب
/// على الهاتف، وتكبر أيقوناتها على التابلت.
class _SectionTiles extends StatelessWidget {
  const _SectionTiles({required this.width});

  /// عرض الصف. (لا يقاس هنا: الشاشة تسأل عن طول ما فيها قبل أن ترسمه.)
  final double width;

  static const _perRow = 3;
  static const _gap = 10.0;

  /// أقل طول لبلاطة اسمها في سطر واحد، فلا تلتصق حافتها بالرسمة.
  static const _least = 125.0;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.sizeOf(context).width >= 520;
    final each = (width - (_perRow - 1) * _gap) / _perRow;
    Widget tile(AppSection t) {
      final word = t.emoji.length > 2; // «أ ب ت» تُكتب ولا تُرسم
      return SectionCard(
        key: Key('toddler_tile_${t.id}'),
        emoji: t.emoji,
        title: t.title,
        color: t.color,
        soon: t.soon,
        iconAsset: t.iconAsset,
        emojiSize: big ? (word ? 44 : 42) : (word ? 30 : 29),
        titleSize: big ? 24 : 16,
        width: each,
        onTap: () => context.push('/section/${t.id}'),
      );
    }

    return Column(children: [
      for (var i = 0; i < toddlerTiles.length; i += _perRow) ...[
        if (i > 0) const SizedBox(height: 12),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _least),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (j, t)
                    in toddlerTiles.skip(i).take(_perRow).indexed) ...[
                  if (j > 0) const SizedBox(width: _gap),
                  Expanded(child: tile(t)),
                ],
              ],
            ),
          ),
        ),
      ],
    ]);
  }
}

/// زر «نراجع؟» يظهر فقط حين يوجد درس مستحق للمراجعة.
class _ReviewButton extends ConsumerWidget {
  const _ReviewButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueReviewProvider).valueOrNull ?? const [];
    if (due.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        height: 64,
        child: FilledButton(
          key: const Key('review_button'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: AppColors.navy,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          ),
          onPressed: () => context.push('/lesson/${due.first}?review=1'),
          child: Semantics(
            label: 'نراجع',
            child: ExcludeSemantics(
              child: EmojiOrText('🔁', size: 32),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر «حصة اليوم»: لوحة أرض الوحدة وزر تشغيل ذهبي ينبض، وبرعم لكل درس
/// يصير زهرة حين يتمّه الطفل. يظهر حين يوجد منهج سنة لفئة الطفل.
class _TodaySessionButton extends ConsumerWidget {
  const _TodaySessionButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(levelUpProvider).valueOrNull != null) {
      return const LevelUpCard();
    }
    final today = ref.watch(todaySessionProvider).valueOrNull;
    if (today == null) return const SizedBox.shrink();
    final s = today.session;
    final land = landForUnit(s.unit);
    final doneCount = s.lessons.where(today.done.contains).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        label: 'حصة اليوم',
        button: true,
        excludeSemantics: true,
        onTap: () => context.push('/session/${s.n}'),
        child: Tactile(
          tapKey: const Key('today_session_button'),
          color: shade(land.tint, -0.3),
          border: Colors.white,
          gradient: false,
          radius: 26,
          padding: EdgeInsets.zero,
          onTap: () => context.push('/session/${s.n}'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: SizedBox(
              height: 84,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(land.asset,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, 0.3),
                      cacheWidth: 720,
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) =>
                          ColoredBox(color: land.tint)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        const Breathing(child: PlayDisc(size: 62)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < s.lessons.length; i++)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  child: EmojiOrText(
                                      i < doneCount ? '🌸' : '🌱',
                                      size: 30),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
