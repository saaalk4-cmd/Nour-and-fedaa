import 'dart:math';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/world_sky.dart';
import 'sections.dart';
import '../../data/providers.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/parent_questions.dart';
import '../session/journey_lands.dart';
import 'level_up_card.dart';

/// شريط التنقل السفلي: كبسولة عائمة، والتبويب الحالي ذهبي.
class HomeTabs extends StatelessWidget {
  const HomeTabs({super.key, this.dark = true});

  final bool dark;

  // أيقونات مجسّمة مثل باقي التطبيق، بدل أيقونات النظام المسطّحة.
  static const _tabs = [
    ('🏠', 'الرئيسية', null),
    ('🗺️', 'دروسي', '/course'),
    ('🏆', 'إنجازاتي', '/achievements'),
    ('👨‍👩‍👧', 'حسابي', '/parent'),
  ];

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.cream : AppColors.navy;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1A2550) : Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.navy.withValues(alpha: 0.06)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8)),
          ],
        ),
        child: LayoutBuilder(builder: (context, box) {
          const name = TextStyle(fontSize: 12, fontWeight: FontWeight.w800);
          final size = sizeToFit(context, _tabs.map((tab) => tab.$2), name,
              box.maxWidth / _tabs.length - 8);
          return Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: Semantics(
                    // التبويب الحالي «محدد» فقط: لا شيء يُفعَّل بالنقر عليه.
                    button: _tabs[i].$3 != null,
                    selected: i == 0,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: _tabs[i].$3 == null
                          ? null
                          : () => context.push(_tabs[i].$3!),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: i == 0
                              ? const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0xFFF0C987), AppColors.gold])
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: Opacity(
                                opacity: i == 0 ? 1 : 0.85,
                                child: EmojiOrText(_tabs[i].$1, size: 21),
                              ),
                            ),
                            Text(_tabs[i].$2,
                                style: name.copyWith(
                                    fontSize: size,
                                    color: i == 0
                                        ? AppColors.navy
                                        : fg.withValues(alpha: 0.8))),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

/// زر القفل الذي يفتح لوحة ولي الأمر.
class ParentLockButton extends StatelessWidget {
  const ParentLockButton(
      {super.key,
      this.color = AppColors.navy,
      this.questions = const QuestionBox([])});

  final Color color;

  /// أسئلة تنتظر ولي الأمر في لوحته: عددها على القفل.
  final QuestionBox questions;

  @override
  Widget build(BuildContext context) {
    // القفل ورقمه يكبران معًا مع الخط، فلا يغطيه الرقم.
    final grow = min(textGrowth(context), 1.5);
    final lock = Icon(Icons.lock_outline, color: color, size: 24 * grow);
    return IconButton(
      tooltip: questions.waiting == 0
          ? 'لوحة ولي الأمر'
          : 'لوحة ولي الأمر: ${questions.forParent}',
      onPressed: () => context.push('/parent'),
      icon: questions.waiting == 0
          ? lock
          : Badge(
              key: const Key('lock_waiting'),
              backgroundColor: AppColors.gold,
              textColor: AppColors.navy,
              largeSize: 16 * grow,
              offset: const Offset(-4, -4) * grow,
              label: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: grow,
                  child: Text(displayDigits(questions.waiting))),
              child: lock,
            ),
    );
  }
}

/// بلاطة قسم مجسّمة بحالتين: مفتوح أو مقفول «قريبًا».
/// [accent] لون دائرة الأيقونة (لون القسم).
/// [width] عرض البلاطة إن عُرف: فيظهر الاسم بحجمه في سطر أو سطرين، ولا تصغر
/// معه الرسمة.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.color,
    required this.onTap,
    this.accent,
    this.soon = false,
    this.textColor = AppColors.navy,
    this.emojiSize = 40,
    this.titleSize = 20,
    this.iconAsset,
    this.width,
  });

  final String emoji;
  final double? width;

  /// أيقونة مجسّمة تحلّ محل الإيموجي (تظهر بلا دائرة: لها ظلّها وعمقها).
  final String? iconAsset;
  final String title;
  final Color color;
  final Color? accent;
  final VoidCallback onTap;
  final bool soon;
  final Color textColor;
  final double emojiSize;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final glyph = EmojiOrText(soon ? '🔒' : emoji,
        size: emojiSize,
        style: TextStyle(
            color: accent == null ? textColor : Colors.white,
            fontWeight: FontWeight.w800,
            height: 1.1));
    const padding = 8.0;
    final inside = switch (width) {
      null => null,
      final w => w - 2 * (padding + Tactile.borderWidth),
    };
    final name = TextStyle(
      color: textColor,
      fontSize: titleSize,
      fontWeight: FontWeight.w800,
    );
    return Opacity(
      opacity: soon ? 0.6 : 1,
      child: Tactile(
        color: color,
        padding: const EdgeInsets.all(padding),
        onTap: soon
            ? () => say(ScaffoldMessenger.of(context), 'قريبًا إن شاء الله',
                done: true, sign: Icons.schedule_rounded)
            : onTap,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (iconAsset != null && !soon)
                  Image.asset(iconAsset!,
                      width: emojiSize * 2.1,
                      height: emojiSize * 2.1,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true)
                else if (accent != null)
                  IconBubble(
                      color: accent!, size: emojiSize * 1.7, child: glyph)
                else
                  ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: inside ?? double.infinity),
                    child: FittedBox(fit: BoxFit.scaleDown, child: glyph),
                  ),
                const SizedBox(height: 6),
                SizedBox(
                  width: inside,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: inside == null
                        ? name
                        : nameStyle(context, title, name, inside),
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
    );
  }
}

/// «حصة اليوم» من منهج السنة: لوحة أرض الوحدة من رحلة براق، فوقها رقم الحصة
/// والوحدة ودرساها، وزر تشغيل ذهبي ينبض.
class TodaySessionCard extends ConsumerWidget {
  const TodaySessionCard({super.key});

  static const _shadow = [
    Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(levelUpProvider).valueOrNull != null) {
      return const LevelUpCard();
    }
    if (ref.watch(courseDoneProvider).valueOrNull ?? false) {
      return const CourseDoneCard();
    }
    final today = ref.watch(todaySessionProvider).valueOrNull;
    if (today == null) return const SizedBox.shrink();
    final s = today.session;
    final land = landForUnit(s.unit);
    final doneCount = s.lessons.where(today.done.contains).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Tactile(
        tapKey: const Key('today_session_card'),
        color: shade(land.tint, -0.3),
        border: Colors.white.withValues(alpha: 0.85),
        gradient: false,
        depth: 7,
        radius: 28,
        padding: EdgeInsets.zero,
        onTap: () => context.push('/session/${s.n}'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          // الرسمة وراء الكلام، والبطاقة تطول له إن كبر.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 184),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(
                  child: Image.asset(land.asset,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, 0.2),
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) =>
                          ColoredBox(color: land.tint)),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.08),
                          Colors.black.withValues(alpha: 0.05),
                          Colors.black.withValues(alpha: 0.62),
                        ],
                        stops: const [0, 0.4, 1],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _GlassChip(
                                    'الحصة ${displayDigits(s.n)} من ${displayDigits(today.total)}'),
                                _GlassChip('📍 ${land.name}'),
                              ],
                            ),
                          ),
                          Material(
                            color: _onPicture,
                            shape: const CircleBorder(),
                            child: IconButton(
                              key: const Key('course_map_button'),
                              tooltip: 'خريطة المنهج',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                  minWidth: 40, minHeight: 40),
                              onPressed: () => context.push('/course'),
                              icon: const Icon(Icons.map_rounded,
                                  color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('حصة اليوم',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 30,
                                            height: 1.1,
                                            fontWeight: FontWeight.w800,
                                            shadows: _shadow)),
                                    Text(s.unitTitle,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                            shadows: _shadow)),
                                  ],
                                ),
                              ),
                              const Breathing(child: PlayDisc(size: 64)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: GlossyBar(
                                  value: s.lessons.isEmpty
                                      ? 0
                                      : doneCount / s.lessons.length,
                                  color: AppColors.sun,
                                  track: _onPicture,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                  '${displayDigits(doneCount)} من ${counted(s.lessons.length, 'درس', 'درسين', 'دروس', 'درسًا')}',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      shadows: _shadow)),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// كحلي شفاف تحت الأبيض المكتوب على رسمة: تظهر الرسمة من ورائه، ويُقرأ ما عليه
/// ولو كانت بيضاء.
const _onPicture = Color(0x990E1630);

class _GlassChip extends StatelessWidget {
  const _GlassChip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: _onPicture,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: EmojiText(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800)),
      );
}

/// قرص تشغيل ذهبي بحافة بيضاء: زر «ابدأ» في بطاقات الرئيسية.
class PlayDisc extends StatelessWidget {
  const PlayDisc({super.key, this.size = 60});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF8DDA4), AppColors.gold],
          ),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Icon(Icons.play_arrow_rounded,
            size: size * 0.66, color: AppColors.navy),
      );
}

/// «عالمي»: بلاطات الأقسام، اثنتان في الصف. طولها من عرضها ([ratio])، وتطول
/// كلها إن كبر الخط فأخذ اسم سطرين.
class WorldGrid extends StatelessWidget {
  const WorldGrid({
    super.key,
    required this.sections,
    required this.iconSize,
    required this.titleSize,
    required this.gap,
    required this.ratio,
  });

  final List<AppSection> sections;
  final double iconSize;
  final double titleSize;
  final double gap;
  final double ratio;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - gap) / 2;
        return GridView(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: width / ratio + _taller(context, width),
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final s in sections)
              s.soon
                  ? SectionCard(
                      emoji: s.emoji,
                      title: s.title,
                      color: AppColors.cream,
                      accent: s.color,
                      iconAsset: s.iconAsset,
                      soon: true,
                      emojiSize: 26,
                      titleSize: 16,
                      onTap: () {},
                    )
                  : WorldTile(
                      emoji: s.emoji,
                      title: s.title,
                      color: s.tile,
                      iconAsset: s.iconAsset,
                      iconSize: iconSize,
                      titleSize: titleSize,
                      onTap: () => context.push('/section/${s.id}'),
                    ),
          ],
        );
      });

  /// ما يزيد به أطول اسم على سطر واحد بالخط المعتاد.
  double _taller(BuildContext context, double width) {
    final inside = width - 2 * (WorldTile._sides + Tactile.borderWidth);
    final style = WorldTile._name(titleSize);
    final tallest = sections
        .map((s) => textHeight(context, s.title,
            nameStyle(context, s.title, style, inside), inside))
        .fold(0.0, max);
    return max(
        0,
        tallest -
            textHeight(context, '0', style, inside,
                scaler: TextScaler.noScaling));
  }
}

/// بلاطة قسم بلون القسم الزاهي: أيقونة مجسّمة كبيرة فوق هالة، والاسم أبيض.
class WorldTile extends StatelessWidget {
  const WorldTile({
    super.key,
    required this.title,
    required this.color,
    required this.onTap,
    this.iconAsset,
    this.emoji = '',
    this.iconSize = 66,
    this.titleSize = 19,
  });

  final String title;
  final Color color;
  final VoidCallback onTap;
  final String? iconAsset;
  final String emoji;
  final double iconSize;
  final double titleSize;

  static const _sides = 8.0;

  static TextStyle _name(double size) => TextStyle(
      color: Colors.white, fontSize: size, fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context) => Tactile(
        color: color,
        border: shade(color, 0.14),
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            children: [
              // فقاعات زينة خافتة في الركنين.
              PositionedDirectional(
                top: -26,
                end: -20,
                child: _bubble(86, 0.16),
              ),
              PositionedDirectional(
                bottom: -30,
                start: -24,
                child: _bubble(80, 0.10),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: _sides, vertical: 10),
                  child: LayoutBuilder(
                    builder: (context, box) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(colors: [
                                Colors.white.withValues(alpha: 0.45),
                                Colors.white.withValues(alpha: 0),
                              ]),
                            ),
                            padding: const EdgeInsets.all(6),
                            child: iconAsset != null
                                ? Image.asset(iconAsset!,
                                    width: iconSize,
                                    height: iconSize,
                                    filterQuality: FilterQuality.medium,
                                    excludeFromSemantics: true)
                                : EmojiOrText(emoji, size: iconSize * 0.7),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: box.maxWidth,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: nameStyle(context, title, _name(titleSize),
                                      box.maxWidth)
                                  .copyWith(shadows: [
                                Shadow(
                                    color: shade(color, -0.25),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2)),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _bubble(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: alpha),
        ),
      );
}

/// تحدّي الأسرة: شريط واحد للأسرة كلها، بلا نصيب لكل طفل.
class FamilyChallengeCard extends ConsumerWidget {
  const FamilyChallengeCard({super.key, this.part = DayPart.morning});

  /// وقت السماء التي خلفها.
  final DayPart part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(familyChallengeProvider).valueOrNull;
    if (c == null) return const SizedBox.shrink();
    final dark = WorldSky.isDark(part);
    final fg = WorldSky.ink(part);
    final title = c.kids > 1 ? 'تحدّي الأسرة هذا الأسبوع' : 'تحدّي الأسبوع';
    final status = c.reached
        ? 'ما شاء الله! حقّقتم هدف الأسبوع'
        : '${displayDigits(c.done)} من ${sessionCount(c.goal)}';
    return Container(
      key: const Key('family_challenge'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? WorldSky.glass(part) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          if (c.kids > 1 && !c.reached)
            EmojiOrText('👨‍👩‍👧', size: 34)
          else
            Icon3D(c.reached ? 'trophy' : 'target', size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: fg, fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                GlossyBar(
                    value: c.fraction,
                    height: 12,
                    color: WorldSky.fill(part),
                    track: WorldSky.track(part)),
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
