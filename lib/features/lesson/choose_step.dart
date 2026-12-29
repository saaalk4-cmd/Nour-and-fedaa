import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/read_along_text.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/providers.dart';
import '../../domain/lesson.dart';
import 'ayah_steps.dart';
import 'choose_layout.dart';
import 'lesson_backdrop.dart';

/// سؤال اختيار: الصورة، والسؤال في فقاعة الفانوس وفوقه زر السماع، وبلاطات
/// الاختيارات. المقاسات على قدّ الشاشة ([ChooseLayout]) فتظهر كلها.
///
/// في الدرس تُعلَّم الإجابة ([solved] و[wrong]) وتظهر لوحة الرد ([below])، وفي
/// «اختبار المستوى» لا صواب ولا خطأ: يختار الطفل فيأتي السؤال التالي.
class ChooseStepView extends StatefulWidget {
  const ChooseStepView({
    super.key,
    required this.step,
    required this.onPick,
    required this.onListen,
    this.textFree = false,
    this.saying = false,
    this.word = -1,
    this.solved = false,
    this.wrong = const {},
    this.below,
  });

  final LessonStep step;

  /// اختار الطفل الخيار رقم i. و tile موضع بلاطته على الصفحة، و all موضع
  /// الاختيارات كلها (يبقيان حين تتبدّل البلاطة بعد الإجابة).
  final void Function(int i, BuildContext tile, BuildContext all) onPick;
  final VoidCallback onListen;

  /// لمن لا يقرؤون: السؤال صورة وزر سماع بلا نص.
  final bool textFree;

  /// الصوت يقرأ الآن الكلمة رقم [word]، فتتلوّن هي أو الخيار الذي هي فيه.
  final bool saying;
  final int word;

  final bool solved;
  final Set<int> wrong;

  /// ما يبقى ظاهرًا تحت الصفحة مهما طالت (لوحة الرد).
  final Widget? below;

  @override
  State<ChooseStepView> createState() => _ChooseStepViewState();
}

class _ChooseStepViewState extends State<ChooseStepView> {
  /// مقاسات السؤال، تُحسب مرة لكل سؤال ومقاس شاشة.
  ChooseLayout? _fit;
  Object? _fitFor;

  /// حجم كلام الاختيارات القصيرة، وحجم الأسماء تحت صورها.
  double _words = 0, _labels = 0;

  ChooseLayout _fitTo(BuildContext context, Size area) {
    final key = (widget.step, area, MediaQuery.textScalerOf(context));
    if (_fitFor != key) {
      _fitFor = key;
      final fit = _fit = ChooseLayout.fit(context, widget.step, area,
          textFree: widget.textFree,
          panel: widget.below != null,
          question: Theme.of(context).textTheme.headlineSmall);
      final tile = fit.shortWidth(area.width - fit.padding.horizontal);
      _words = fit.wordSize(context, widget.step, tile);
      _labels = fit.labelSize(context, widget.step, tile);
    }
    return _fit!;
  }

  /// كلمة السؤال الملوّنة (-1 = لا شيء، أو أن الصوت يقرأ الخيارات).
  int get _leadWord =>
      widget.saying && widget.word < widget.step.leadWords ? widget.word : -1;

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: LayoutBuilder(builder: (context, area) {
        final fit = _fitTo(context, area.biggest);
        final width = area.maxWidth - fit.padding.horizontal;
        return Column(
          children: [
            Expanded(
                // سؤال على آية: يظهر معها، فلا تدفع اختياراته حين تصل.
                child: WhenReady(
              patience: null,
              data: [if (step.ayah > 0) surahProvider(step.surah)],
              child: MoreBelow(
                show: !widget.solved,
                child: SingleChildScrollView(
                  padding: fit.padding,
                  child: Column(
                    children: [
                      // الآية من المصدر وكلماتها الملوّنة فوق السؤال.
                      if (step.ayah > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: AyahCard(step: step),
                        ),
                      if (widget.textFree)
                        ..._toddlerQuestion(step, t, fit)
                      else ...[
                        if (step.prompt != null) _prompt(step, fit),
                        QuestionBubble(
                          step.question!,
                          style: t.headlineSmall
                              ?.copyWith(fontSize: fit.questionSize),
                          mascot: !widget.solved && widget.wrong.isEmpty,
                          word: _leadWord,
                          speaker: step.audio == null
                              ? null
                              : _questionAudio(step, size: 36),
                        ),
                      ],
                      SizedBox(height: fit.gap),
                      Builder(
                        builder: (all) => Wrap(
                          alignment: WrapAlignment.center,
                          spacing: fit.spacing,
                          runSpacing: fit.spacing,
                          children: [
                            for (var i = 0; i < step.options.length; i++)
                              Builder(
                                builder: (tile) => _optionTile(step, i, fit,
                                    short: fit.shortWidth(width),
                                    tile: tile,
                                    all: all),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )),
            if (widget.below case final below?) below,
          ],
        );
      }),
    );
  }

  Widget _prompt(LessonStep step, ChooseLayout fit) => PopIn(
        child: EmojiOrText(step.prompt!,
            key: const Key('choose_prompt'),
            size: fit.picture,
            style: ChooseLayout.pictureStyle.copyWith(color: AppColors.navy)),
      );

  Widget _questionAudio(LessonStep step, {required double size}) => IconButton(
        key: const Key('question_audio'),
        tooltip: 'اسمع السؤال',
        iconSize: size,
        color: AppColors.navy,
        icon: const Icon(Icons.volume_up_rounded),
        onPressed: widget.onListen,
      );

  /// لمن لا يقرؤون: صورة السؤال وبجانبها زر كبير يسمّعه.
  List<Widget> _toddlerQuestion(
      LessonStep step, TextTheme t, ChooseLayout fit) {
    final audio = step.audio != null;
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (audio) _questionAudio(step, size: 72),
          if (step.prompt != null) Flexible(child: _prompt(step, fit)),
        ],
      ),
      // لا صوت بعد: السؤال بخط صغير ليقرأه ولي الأمر للطفل.
      if (!audio)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: EmojiText('👨‍👩‍👧 ${step.question!}',
              key: const Key('parent_reads_question'),
              textAlign: TextAlign.center,
              style: t.titleSmall
                  ?.copyWith(color: AppColors.navy.withValues(alpha: 0.75))),
        ),
    ];
  }

  /// [short] عرض البلاطة القصيرة، و[tile] موضع هذا الاختيار و[all] موضع
  /// الاختيارات كلها على الصفحة (يبقيان حين تتبدّل البلاطة بعد الإجابة).
  Widget _optionTile(LessonStep step, int i, ChooseLayout fit,
      {required double short,
      required BuildContext tile,
      required BuildContext all}) {
    final solved = widget.solved;
    final long = fit.long;
    final labels = step.optionLabels.isNotEmpty && !widget.textFree;
    final isRight = solved && i == step.answer;
    final isWrong = widget.wrong.contains(i);
    // الخيار الذي يقرؤه الصوت الآن يتوهّج ذهبيًا ليربط الطفل الكلمة بصوتها.
    final lit =
        widget.saying && !solved && !isWrong && step.optionAt(widget.word) == i;
    final bg = isRight
        ? const Color(0xFFC6EBB6)
        : isWrong
            ? Colors.grey.shade300
            : lit
                ? const Color(0xFFFFF3CC)
                : Colors.white;
    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: ChooseLayout.shortPadding),
          child: long
              ? Text(step.options[i],
                  textAlign: TextAlign.center, style: fit.longStyle)
              : EmojiOrText(step.options[i],
                  size: emojiAsset(step.options[i]) == null
                      ? _words
                      : fit.pictureSize(labels: labels),
                  style: ChooseLayout.shortStyle),
        ),
        if (labels)
          Text(step.optionLabels[i],
              textAlign: TextAlign.center,
              style: ChooseLayout.labelStyle.copyWith(fontSize: _labels)),
      ],
    );
    final button = Shake(
      trigger: isWrong ? 1 : 0,
      child: SparkleBurst(
        active: isRight,
        child: Tactile(
          tapKey: Key('option_$i'),
          sound: false,
          color: bg,
          radius: 24,
          depth: ChooseLayout.depth,
          padding: EdgeInsets.zero,
          border: isRight
              ? AppColors.leaf
              : lit
                  ? AppColors.gold
                  : null,
          gradient: false,
          onTap: solved || isWrong ? null : () => widget.onPick(i, tile, all),
          child: Container(
            width: long ? ChooseLayout.longWidth : short,
            height: long ? null : fit.shortHeight,
            constraints:
                long ? BoxConstraints(minHeight: fit.longHeight) : null,
            padding: long ? fit.longPadding(context, step) : EdgeInsets.zero,
            // البلاطة القصيرة ثابتة المقاس: ما كبّره خط الجهاز يصغر حتى تسعه.
            child: long
                ? content
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(width: short, child: content)),
          ),
        ),
      ),
    );
    final glow = AnimatedScale(
      key: Key('option_glow_$i'),
      scale: lit ? 1.06 : 1,
      duration: const Duration(milliseconds: 160),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            if (lit)
              BoxShadow(
                  color: AppColors.gold.withValues(alpha: 0.55),
                  blurRadius: 18,
                  spreadRadius: 1),
          ],
        ),
        child: button,
      ),
    );
    if (!isRight) return glow;
    // الإجابة الصحيحة: شارة ✓ خضراء تقفز على ركنها.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        glow,
        PositionedDirectional(
          top: -10,
          end: -8,
          child: PopIn(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.leaf,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: const Icon(Icons.check_rounded,
                  color: Colors.white, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

/// السؤال جوه فقاعة بيضا جنب الفانوس، كأنه هو اللي بيسأل، وفوقه زر السماع.
class QuestionBubble extends StatelessWidget {
  const QuestionBubble(
    this.text, {
    super.key,
    required this.style,
    this.mascot = true,
    this.word = -1,
    this.speaker,
  });

  final String text;
  final TextStyle? style;

  /// الفانوس بينزل تحت مع التشجيع لما الطفل يجاوب.
  final bool mascot;

  /// الكلمة التي ينطقها الصوت الآن (-1 = لا شيء).
  final int word;
  final Widget? speaker;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (speaker != null)
                SizedBox(
                    height: ChooseLayout.speaker,
                    child:
                        Align(alignment: Alignment.topCenter, child: speaker)),
              SizedBox(
                width: ChooseLayout.mascot,
                height: ChooseLayout.mascot,
                child: mascot
                    ? const Mascot(
                        size: ChooseLayout.mascot, pose: MascotPose.explain)
                    : null,
              ),
            ],
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(22),
                  topEnd: Radius.circular(22),
                  bottomEnd: Radius.circular(22),
                  bottomStart: Radius.circular(6),
                ).resolve(Directionality.of(context)),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: ReadAlongText(text,
                  key: const Key('question_text'), word: word, style: style),
            ),
          ),
        ],
      );
}
