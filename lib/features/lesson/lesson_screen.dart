import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/course_session.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/lesson.dart';
import '../../domain/praise.dart';
import 'quran_hadith_steps.dart';

/// شاشة الدرس: استماع ← ترديد ← مكافأة. بلا قراءة، أزرار كبيرة.
class LessonScreen extends ConsumerWidget {
  const LessonScreen({super.key, required this.lessonId, this.review = false});

  final String lessonId;

  /// مراجعة لدرس سبق إتمامه: لا نجوم جديدة، ويُجدول موعد المراجعة التالي.
  final bool review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref.watch(lessonProvider(lessonId));
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        title: lesson.maybeWhen(
          data: (l) => l.textFreeForChild
              ? const SizedBox.shrink()
              : Text(
                  l.subtitle == null ? l.title : '${l.title} – ${l.subtitle}'),
          orElse: () => const SizedBox.shrink(),
        ),
      ),
      body: lesson.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) =>
            const Center(child: Text('تعذّر تحميل الدرس، حاول لاحقًا')),
        data: (l) => _LessonRunner(lesson: l, review: review),
      ),
    );
  }
}

class _LessonRunner extends ConsumerStatefulWidget {
  const _LessonRunner({required this.lesson, required this.review});

  final Lesson lesson;
  final bool review;

  @override
  ConsumerState<_LessonRunner> createState() => _LessonRunnerState();
}

class _LessonRunnerState extends ConsumerState<_LessonRunner> {
  int _index = 0;
  int _repeats = 0;
  bool _playing = false;
  bool _heard = false;
  int _earned = 0;
  List<BadgeDef> _newBadges = const [];
  bool _saved = false;
  final Set<int> _wrong = {};
  bool _solved = false;

  LessonStep get _step => widget.lesson.steps[_index];

  bool get _textFree => widget.lesson.textFreeForChild;

  @override
  void initState() {
    super.initState();
    _autoPlayQuestion();
  }

  void _next() {
    setState(() {
      _index++;
      _repeats = 0;
      _heard = false;
      _wrong.clear();
      _solved = false;
      if (_step.type == StepType.reward) _complete();
    });
    _autoPlayQuestion();
  }

  /// البراعم لا يقرؤون: سؤال اللعبة يُقرأ تلقائيًا عند ظهوره.
  void _autoPlayQuestion() {
    final s = _step;
    if (_textFree && s.type == StepType.choose && s.audio != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(lessonAudioProvider).playAsset(s.audio!);
      });
    }
  }

  Future<void> _complete() async {
    if (_saved) return;
    _saved = true;
    final childId = ref.read(selectedChildIdProvider);
    if (childId == null) return;
    if (widget.review) {
      await ref
          .read(reviewRepositoryProvider)
          .recordReview(childId, widget.lesson.id, remembered: true);
      ref.invalidate(dueReviewProvider);
      ref.read(syncServiceProvider)?.pushChildInBackground(childId);
      return;
    }
    final added = await ref.read(progressRepositoryProvider).complete(
          childId: childId,
          lessonId: widget.lesson.id,
          stars: _step.stars,
        );
    final child = await ref.read(selectedChildProvider.future);
    final course = child == null
        ? const <CourseSession>[]
        : await ref.read(sessionRepositoryProvider).forBand(child.band());
    final fresh = await ref
        .read(badgeRepositoryProvider)
        .evaluate(childId, course: course);
    ref.read(syncServiceProvider)?.pushChildInBackground(childId);
    // درس اليوم تمّ: لا داعي لتذكير اليوم، ونص الغد يذكر الحصة الجديدة.
    ref.read(reminderServiceProvider).refresh();
    ref.invalidate(familyChallengeProvider);
    ref.invalidate(selectedChildProvider);
    ref.invalidate(dueReviewProvider);
    if (mounted) {
      setState(() {
        _earned = added;
        _newBadges = fresh;
      });
    }
  }

  Future<void> _play() async {
    if (_playing) return;
    setState(() => _playing = true);
    final audio = ref.read(lessonAudioProvider);
    final stepAudio = _step.audio;
    // صوت الخطوة إن وُجد (درس طويل بعدة مقاطع)، وإلا صوت الدرس.
    await (stepAudio != null
        ? audio.playAsset(stepAudio)
        : audio.play(widget.lesson));
    if (!mounted) return;
    setState(() {
      _playing = false;
      _heard = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    switch (_step.type) {
      case StepType.listen:
        return _page(
          emoji: _step.prompt ?? widget.lesson.icon ?? '🎧',
          button: _bigButton(
            key: const Key('listen_button'),
            icon: _playing ? Icons.graphic_eq : Icons.play_arrow_rounded,
            onTap: _play,
          ),
          next: _heard ? _nextButton() : null,
        );
      case StepType.repeat:
        final times = _step.times;
        return _page(
          emoji: _step.prompt ?? widget.lesson.icon ?? '🗣️',
          progress: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < times; i++)
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    i < _repeats
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 40,
                    color: AppColors.gold,
                  ),
                ),
            ],
          ),
          button: _bigButton(
            key: const Key('repeat_button'),
            icon: Icons.mic_rounded,
            onTap: _repeats >= times ? null : () => setState(() => _repeats++),
          ),
          next: _repeats >= times ? _nextButton() : null,
        );
      case StepType.choose:
        return _choose(_step);
      case StepType.surah:
        return SurahStepView(
          key: ValueKey('surah_$_index'),
          step: _step,
          textFree: widget.lesson.textFreeForChild,
          icon: widget.lesson.icon ?? '🎧',
          onDone: () => setState(() => _heard = true),
          next: _heard ? _nextButton() : null,
        );
      case StepType.hadith:
        return HadithStepView(step: _step, next: _nextButton());
      case StepType.reward:
        return ConfettiBurst(
            child: _page(
          emoji: '🌟',
          hero: const Mascot(size: 160, pose: MascotPose.cheer),
          progress: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _step.stars; i++)
                PopIn(
                  delayMs: 150 * i,
                  child: const Icon(Icons.star_rounded,
                      size: 64, color: AppColors.gold),
                ),
            ],
          ),
          caption: [
            _earned > 0
                ? '${praiseFor(widget.lesson.id)} +${toArabicDigits(_earned)}'
                : praiseFor(widget.lesson.id),
            for (final b in _newBadges) '${b.emoji} ${b.title}',
          ].join('\n'),
          next: FilledButton(
            key: const Key('finish_button'),
            style: _nextStyle,
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
            child: const Icon(Icons.check_rounded, size: 40),
          ),
        ));
    }
  }

  static final _nextStyle = FilledButton.styleFrom(
    backgroundColor: AppColors.navy,
    foregroundColor: AppColors.cream,
    minimumSize: const Size(140, 72),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(36)),
  );

  Widget _nextButton() => FilledButton(
        key: const Key('next_button'),
        style: _nextStyle,
        onPressed: _next,
        // arrow_forward ينعكس تلقائيًا في RTL فيشير لليسار (للأمام).
        child: const Icon(Icons.arrow_forward_rounded, size: 40),
      );

  Widget _bigButton({
    required Key key,
    required IconData icon,
    required VoidCallback? onTap,
  }) =>
      Material(
        color: onTap == null ? Colors.grey.shade400 : AppColors.terracotta,
        shape: const CircleBorder(),
        child: InkWell(
          key: key,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 160,
            height: 160,
            child: Icon(icon, size: 90, color: Colors.white),
          ),
        ),
      );

  Widget _page({
    required String emoji,
    Widget? hero,
    Widget? button,
    Widget? progress,
    String? caption,
    Widget? next,
  }) =>
      SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                hero ?? Text(emoji, style: const TextStyle(fontSize: 96)),
                const SizedBox(height: 24),
                if (progress != null) ...[progress, const SizedBox(height: 24)],
                if (caption != null) ...[
                  Text(caption,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 24),
                ],
                if (button != null) ...[button, const SizedBox(height: 32)],
                SizedBox(height: 72, child: next),
              ],
            ),
          ),
        ),
      );

  /// سؤال اختيار: الخطأ يُعلَّم بلطف ويُعاد المحاولة بلا خصم، والصحيح يفتح «التالي».
  Widget _choose(LessonStep step) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (step.prompt != null)
              Text(step.prompt!,
                  key: const Key('choose_prompt'),
                  style: const TextStyle(
                      fontSize: 110,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy)),
            if (!_textFree)
              Text(step.question!,
                  textAlign: TextAlign.center, style: t.headlineSmall)
            else if (step.audio == null)
              // لا صوت بعد: السؤال بخط صغير ليقرأه ولي الأمر للطفل.
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('👨‍👩‍👧 ${step.question!}',
                    key: const Key('parent_reads_question'),
                    textAlign: TextAlign.center,
                    style: t.titleSmall?.copyWith(color: Colors.black54)),
              ),
            if (step.audio != null)
              IconButton(
                key: const Key('question_audio'),
                tooltip: 'اسمع السؤال',
                iconSize: _textFree ? 72 : 44,
                color: AppColors.navy,
                icon: const Icon(Icons.volume_up_rounded),
                onPressed: () =>
                    ref.read(lessonAudioProvider).playAsset(step.audio!),
              ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                for (var i = 0; i < step.options.length; i++)
                  _optionTile(step, i),
              ],
            ),
            const SizedBox(height: 16),
            // بعد الخطأ: الفانوس يفكّر مع الطفل، تشجيع لا لوم.
            SizedBox(
              height: 72,
              child: _wrong.isNotEmpty && !_solved
                  ? Row(
                      key: const Key('try_again'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Mascot(size: 68, pose: MascotPose.think),
                        const SizedBox(width: 8),
                        _textFree
                            ? const Text('🔁', style: TextStyle(fontSize: 32))
                            : Text('حاول مرة أخرى', style: t.titleMedium),
                      ],
                    )
                  : null,
            ),
            const SizedBox(height: 16),
            SizedBox(height: 72, child: _solved ? _nextButton() : null),
          ],
        ),
      ),
    );
  }

  Widget _optionTile(LessonStep step, int i) {
    final isRight = _solved && i == step.answer;
    final isWrong = _wrong.contains(i);
    final bg = isRight
        ? const Color(0xFFCFE8C9)
        : isWrong
            ? Colors.grey.shade300
            : Colors.white;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        key: Key('option_$i'),
        borderRadius: BorderRadius.circular(24),
        onTap: _solved || isWrong
            ? null
            : () => setState(() {
                  if (i == step.answer) {
                    _solved = true;
                  } else {
                    _wrong.add(i);
                  }
                }),
        child: Container(
          width: _isLong(step) ? 300 : 130,
          height: _isLong(step) ? null : 140,
          constraints:
              _isLong(step) ? const BoxConstraints(minHeight: 96) : null,
          padding: _isLong(step)
              ? const EdgeInsets.symmetric(vertical: 12)
              : EdgeInsets.zero,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _optionText(step.options[i], long: _isLong(step)),
              ),
              if (step.optionLabels.isNotEmpty && !_textFree)
                Text(step.optionLabels[i],
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  /// خيارات الجُمل الطويلة (مواقف الأخلاق) تُعرض صفًّا عريضًا يلتفّ نصّه.
  static bool _isLong(LessonStep step) =>
      step.options.any((o) => o.runes.length > 8);

  static Widget _optionText(String o, {required bool long}) {
    final n = o.runes.length;
    if (!long && n <= 2) {
      return Text(o,
          style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w700));
    }
    if (!long) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(o,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
      );
    }
    return Text(o,
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700));
  }
}
