import 'dart:async';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/feedback/sfx.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/paused_content.dart';
import '../../core/widgets/read_along_text.dart';
import '../../core/widgets/tactile.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/course_session.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/co_play.dart';
import '../../domain/lesson.dart';
import '../../domain/praise.dart';
import '../../domain/read_along.dart';
import 'ayah_steps.dart';
import 'co_play_card.dart';
import 'game_steps.dart';
import 'lesson_backdrop.dart';
import 'meanings_view.dart';
import 'quran_hadith_steps.dart';

/// شاشة الدرس: استماع ← ترديد ← مكافأة. بلا قراءة، أزرار كبيرة.
class LessonScreen extends ConsumerWidget {
  const LessonScreen({super.key, required this.lessonId, this.review = false});

  final String lessonId;

  /// مراجعة لدرس سبق إتمامه: لا نجوم جديدة، ويُجدول موعد المراجعة التالي.
  final bool review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // أوقفه فريق براق مؤقتًا للمراجعة: لا يُعرض ولا يُحسب.
    if (ref.watch(pausedLessonsProvider).contains(lessonId)) {
      return const PausedContentScreen();
    }
    final lesson = ref.watch(lessonProvider(lessonId));
    final String? section = lesson.maybeWhen(
        data: (l) => lessonArt(section: l.section, sourceType: l.sourceType),
        orElse: () => null);
    return LessonBackdrop(
        section: section,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            title: lesson.maybeWhen(
              data: (l) => l.textFreeForChild
                  ? const SizedBox.shrink()
                  : Text(l.subtitle == null
                      ? l.title
                      : '${l.title} – ${l.subtitle}'),
              orElse: () => const SizedBox.shrink(),
            ),
          ),
          body: lesson.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) =>
                const Center(child: Text('تعذّر تحميل الدرس، حاول لاحقًا')),
            data: (l) => _LessonRunner(lesson: l, review: review),
          ),
        ));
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

  /// أخطاء الطفل في أسئلة الاختيار طول الدرس (بتتسجّل أول مرة يخلّصه بس).
  int _mistakes = 0;

  late final LessonAudio _audio;

  /// القراءة مع الصوت: صوت الخطوة يُقرأ الآن، والكلمة التي ينطقها.
  bool _saying = false;
  int _word = -1;

  /// يزيد مع كل مقطع أو إسكات، فلا يُطفئ مقطعٌ قديم انتهى تلوينَ الجديد.
  int _clipRun = 0;
  StreamSubscription<Duration>? _progress;

  LessonStep get _step => widget.lesson.steps[_index];

  bool get _textFree => widget.lesson.textFreeForChild;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(lessonAudioProvider);
    if (_audio case final AudioProgress p) {
      _progress = p.position.listen(_onPosition);
    }
    _autoPlayQuestion();
  }

  @override
  void dispose() {
    _progress?.cancel();
    if (_saying) _audio.stop();
    super.dispose();
  }

  /// يقرأ صوت الخطوة، وتتلوّن الكلمة التي ينطقها والخيار الذي يقرؤه.
  Future<void> _say(String clip) {
    final run = ++_clipRun;
    setState(() {
      _saying = true;
      _word = -1;
    });
    return _audio.playAsset(clip).then((_) {
      if (mounted && run == _clipRun) _quiet();
    });
  }

  /// يسكت صوت الخطوة ويطفئ التلوين.
  void _hush() {
    if (!_saying) return;
    _clipRun++;
    _quiet();
    _audio.stop();
  }

  void _quiet() {
    if (!_saying && _word == -1) return;
    setState(() {
      _saying = false;
      _word = -1;
    });
  }

  void _onPosition(Duration d) {
    final marks = _step.audioMarks;
    if (!mounted || !_saying || marks == null) return;
    // سبق خفيف: تتلوّن الكلمة مع أول صوتها لا بعده.
    final w = wordAt(marks, d.inMilliseconds + 80);
    if (w != _word) setState(() => _word = w);
  }

  /// الكلمة الملوّنة في السؤال أو القطعة (-1 = لا شيء).
  int get _leadWord => _saying && _word < _step.leadWords ? _word : -1;

  void _next() {
    _hush();
    if (_index + 1 < widget.lesson.steps.length &&
        widget.lesson.steps[_index + 1].type != StepType.reward) {
      Sfx.play(SfxSound.step);
    }
    setState(() {
      _index++;
      _repeats = 0;
      _heard = false;
      _wrong.clear();
      _solved = false;
      if (_step.type == StepType.reward) {
        Sfx.play(SfxSound.cheer);
        _complete();
      }
    });
    _autoPlayQuestion();
  }

  /// البراعم لا يقرؤون، والأطفال (5–7) يتعلمون القراءة: السؤال يُقرأ تلقائيًا
  /// عند ظهوره، وتتلوّن كلماته وخياراته مع الصوت ليتابعها الطفل بعينه.
  void _autoPlayQuestion() {
    final s = _step;
    final young = _textFree || widget.lesson.band == AgeBand.atfal;
    if (young && s.type == StepType.choose && s.audio != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_step, s)) _say(s.audio!);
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
    if (_textFree) ref.read(toddlerSittingProvider.notifier).state++;
    final added = await ref.read(progressRepositoryProvider).complete(
          childId: childId,
          lessonId: widget.lesson.id,
          stars: _step.stars,
          mistakes: _mistakes,
        );
    final child = await ref.read(selectedChildProvider.future);
    final course = child == null
        ? const <CourseSession>[]
        : await ref.read(sessionRepositoryProvider).forChild(child);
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

  void _gameSolved() {
    Sfx.play(SfxSound.cheer);
    setState(() => _solved = true);
  }

  Future<void> _play() async {
    if (_playing) return;
    setState(() => _playing = true);
    final stepAudio = _step.audio;
    final at = _index;
    // صوت الخطوة إن وُجد (درس طويل بعدة مقاطع)، وإلا صوت الدرس.
    await (stepAudio != null ? _say(stepAudio) : _audio.play(widget.lesson));
    if (!mounted) return;
    setState(() {
      _playing = false;
      // انتقل الطفل قبل أن ينتهي الصوت: لا يُحسب سماعًا للخطوة الجديدة.
      if (_index == at) _heard = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.lesson.steps.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.navy.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 3)),
                    ],
                  ),
                  child: GlossyBar(
                    key: const Key('lesson_progress'),
                    value: steps <= 1 ? 1 : _index / (steps - 1),
                    height: 16,
                    color: sectionAccent(lessonArt(
                        section: widget.lesson.section,
                        sourceType: widget.lesson.sourceType)),
                    track: const Color(0xFFF1E7D3),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon3D('star', size: 34),
            ],
          ),
        ),
        Expanded(child: StepTransition(index: _index, child: _stepView())),
      ],
    );
  }

  Widget _stepView() {
    switch (_step.type) {
      case StepType.listen:
        return _page(
          emoji: _step.prompt ?? widget.lesson.icon ?? '🎧',
          hero: _withMascot(
              _step.prompt ?? widget.lesson.icon ?? '🎧', MascotPose.explain),
          button: _bigButton(
            key: const Key('listen_button'),
            icon: _playing ? Icons.graphic_eq : Icons.play_arrow_rounded,
            onTap: _play,
          ),
          next: _heard ? _nextButton() : null,
        );
      case StepType.read:
        return _page(
          emoji: '📖',
          hero: Container(
            key: const Key('read_passage'),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            child: ReadAlongText(
              _step.prompt ?? '',
              word: _leadWord,
              textAlign: TextAlign.start,
              style: const TextStyle(
                  fontSize: 24, height: 1.9, color: AppColors.navy),
            ),
          ),
          caption: 'اقرأ القطعة جيدًا، ثم أجب عن الأسئلة',
          button: _step.audio == null
              ? null
              : _bigButton(
                  key: const Key('listen_button'),
                  icon: _playing ? Icons.graphic_eq : Icons.play_arrow_rounded,
                  onTap: _play,
                ),
          // الطفل يقدر يقرأ من غير ما يسمع، فـ«التالي» ظاهر من الأول.
          next: _nextButton(),
        );
      case StepType.repeat:
        final times = _step.times;
        return _page(
          emoji: _step.prompt ?? widget.lesson.icon ?? '🗣️',
          hero: _withMascot(_step.prompt ?? widget.lesson.icon ?? '🗣️',
              _repeats >= times ? MascotPose.clap : MascotPose.point),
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
          meanings: showsMeanings(widget.lesson.band),
          icon: widget.lesson.icon ?? '🎧',
          onDone: () => setState(() => _heard = true),
          next: _heard ? _nextButton() : null,
        );
      case StepType.hadith:
        return HadithStepView(step: _step, next: _nextButton());
      case StepType.ayah:
        return AyahStepView(
            key: ValueKey('step_ayah_$_index'),
            step: _step,
            next: _nextButton());
      case StepType.match:
        return MatchStepView(
          key: ValueKey('step_match_$_index'),
          step: _step,
          textFree: _textFree,
          onSolved: _gameSolved,
          next: _solved ? _nextButton() : null,
        );
      case StepType.order:
        return OrderStepView(
          key: ValueKey('step_order_$_index'),
          step: _step,
          textFree: _textFree,
          onSolved: _gameSolved,
          next: _solved ? _nextButton() : null,
        );
      case StepType.trace:
        return TraceStepView(
          key: ValueKey('step_trace_$_index'),
          step: _step,
          textFree: _textFree,
          onSolved: _gameSolved,
          next: _solved ? _nextButton() : null,
        );
      case StepType.memory:
        return MemoryStepView(
          key: ValueKey('step_memory_$_index'),
          step: _step,
          textFree: _textFree,
          onSolved: _gameSolved,
          next: _solved ? _nextButton() : null,
        );
      case StepType.reward:
        return RewardBackdrop(
            child: ConfettiBurst(
                child: _page(
          emoji: '🌟',
          hero: const Mascot(size: 160, pose: MascotPose.cheer),
          progress: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _step.stars; i++)
                PopIn(
                  delayMs: 150 * i,
                  child: _StarChime(
                    delayMs: 350 + 150 * i,
                    child: const Icon(Icons.star_rounded,
                        size: 64, color: AppColors.gold),
                  ),
                ),
            ],
          ),
          caption: [
            _earned > 0
                ? '${praiseFor(widget.lesson.id)} +${displayDigits(_earned)}'
                : praiseFor(widget.lesson.id),
            for (final b in _newBadges) '${b.emoji} ${b.title}',
          ].join('\n'),
          button: _textFree && !widget.review
              ? CoPlayCard(
                  section: widget.lesson.section,
                  calm: ref.watch(toddlerSittingProvider) >=
                      toddlerLessonsPerSitting,
                )
              : null,
          next: _wideButton(
            key: const Key('finish_button'),
            icon: Icons.check_rounded,
            color: AppColors.leaf,
            onTap: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
        )));
    }
  }

  Widget _wideButton({
    required Key key,
    required IconData icon,
    required VoidCallback onTap,
    Color color = AppColors.navy,
    double width = 64,
  }) =>
      Tactile(
        tapKey: key,
        color: color,
        radius: 32,
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: width),
        onTap: onTap,
        // arrow_forward ينعكس تلقائيًا في RTL فيشير لليسار (للأمام).
        child: Icon(icon, size: 40, color: Colors.white),
      );

  /// [compact] في لوحة الرد: أضيق، وأخضر يكمّل فرحة الإجابة الصحيحة.
  Widget _nextButton({bool compact = false}) => _wideButton(
        key: const Key('next_button'),
        icon: Icons.arrow_forward_rounded,
        color: compact ? AppColors.leaf : AppColors.navy,
        width: compact ? 34 : 64,
        onTap: _next,
      );

  Widget _bigButton({
    required Key key,
    required IconData icon,
    required VoidCallback? onTap,
  }) =>
      Tactile(
        tapKey: key,
        color: onTap == null ? const Color(0xFFB9B4AA) : AppColors.terracotta,
        radius: 80,
        depth: 8,
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: SizedBox(
          width: 156,
          height: 156,
          child: Icon(icon, size: 90, color: Colors.white),
        ),
      );

  /// رمز الخطوة ومعه الفانوس بوضعية تناسبها (يشرح، يشير، يصفّق).
  Widget _withMascot(String emoji, MascotPose pose) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mascot(size: 112, pose: pose),
          const SizedBox(width: 8),
          if (emoji == '🎧')
            const Icon3D('listen', size: 110)
          else
            Flexible(child: EmojiOrText(emoji, size: 88)),
        ],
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
                hero ?? EmojiOrText(emoji, size: 96),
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
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                children: [
                  // سؤال على آية: الآية من المصدر وكلماتها الملوّنة فوق السؤال.
                  if (step.ayah > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: AyahCard(
                          key: ValueKey('choose_ayah_$_index'), step: step),
                    ),
                  if (step.prompt != null)
                    PopIn(
                      child: EmojiOrText(step.prompt!,
                          key: const Key('choose_prompt'),
                          size: 110,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy)),
                    ),
                  if (!_textFree)
                    _questionBubble(step.question!, t,
                        mascot: !_solved && _wrong.isEmpty, word: _leadWord)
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
                      onPressed: () => _say(step.audio!),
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
                ],
              ),
            ),
          ),
          _feedbackPanel(t),
        ],
      ),
    );
  }

  /// لوحة الرد تطلع من تحت وتفضل ظاهرة مهما طالت الخيارات: بعد الصح الفانوس
  /// يفرح وزر «التالي» قدّام الطفل ومعه سطر القاعدة إن وُجد، وبعد الخطأ يفكّر
  /// معه (تشجيع بلا لوم).
  Widget _feedbackPanel(TextTheme t) {
    final tip = _textFree ? null : _step.tip;
    final Widget? panel = _solved
        ? _panel(
            key: const Key('well_done'),
            color: const Color(0xFFE3F6DC),
            edge: AppColors.leaf,
            pose: MascotPose.cheer,
            label: _textFree
                ? EmojiOrText('⭐', size: 34)
                : Text('أحسنت!',
                    style: t.headlineSmall?.copyWith(
                        color: shade(AppColors.leaf, -0.2),
                        fontWeight: FontWeight.w800)),
            action: _nextButton(compact: true),
            tip: tip == null ? null : _tipLine(tip, t),
          )
        : _wrong.isNotEmpty
            ? _panel(
                key: const Key('try_again'),
                color: const Color(0xFFFFF4D8),
                edge: AppColors.sun,
                pose: MascotPose.think,
                label: _textFree
                    ? EmojiOrText('🔁', size: 32)
                    : Text('حاول مرة أخرى',
                        style: t.titleLarge?.copyWith(
                            color: AppColors.navy,
                            fontWeight: FontWeight.w800)),
              )
            : null;
    final child = panel ??
        const SizedBox(key: ValueKey('no_feedback'), width: double.infinity);
    if (!StepTransition.animate) return child;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (c, a) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(a),
        child: c,
      ),
      child: child,
    );
  }

  Widget _panel({
    required Key key,
    required Color color,
    required Color edge,
    required MascotPose pose,
    required Widget label,
    Widget? action,
    Widget? tip,
  }) =>
      Container(
        key: key,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: edge, width: 3)),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, -4)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Mascot(size: 64, pose: pose),
                const SizedBox(width: 8),
                Expanded(
                    child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: label)),
                if (action != null) action,
              ],
            ),
            if (tip != null) tip,
          ],
        ),
      );

  /// سطر القاعدة تحت «أحسنت!»: لماذا هذه هي الإجابة (بعرض اللوحة كلها).
  Widget _tipLine(String tip, TextTheme t) => Container(
        key: const Key('choose_tip'),
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 12, 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(child: EmojiOrText('💡', size: 20)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(tip,
                  style: t.titleMedium?.copyWith(
                      color: AppColors.navy,
                      height: 1.45,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  Widget _optionTile(LessonStep step, int i) {
    final isRight = _solved && i == step.answer;
    final isWrong = _wrong.contains(i);
    // الخيار الذي يقرؤه الصوت الآن يتوهّج ذهبيًا ليربط الطفل الكلمة بصوتها.
    final lit = _saying && !_solved && !isWrong && step.optionAt(_word) == i;
    final bg = isRight
        ? const Color(0xFFC6EBB6)
        : isWrong
            ? Colors.grey.shade300
            : lit
                ? const Color(0xFFFFF3CC)
                : Colors.white;
    final tile = Shake(
      trigger: isWrong ? 1 : 0,
      child: SparkleBurst(
        active: isRight,
        child: Tactile(
          tapKey: Key('option_$i'),
          sound: false,
          color: bg,
          radius: 24,
          depth: 5,
          padding: EdgeInsets.zero,
          border: isRight
              ? AppColors.leaf
              : lit
                  ? AppColors.gold
                  : null,
          gradient: false,
          onTap: _solved || isWrong
              ? null
              : () {
                  // الطفل اختار: يسكت الصوت قبل نغمة الرد.
                  _hush();
                  setState(() {
                    if (i == step.answer) {
                      _solved = true;
                      Sfx.play(SfxSound.correct);
                    } else {
                      _wrong.add(i);
                      _mistakes++;
                      Sfx.play(SfxSound.wrong);
                    }
                  });
                },
          child: Container(
            width: _isLong(step) ? 300 : 130,
            height: _isLong(step) ? null : 136,
            constraints:
                _isLong(step) ? const BoxConstraints(minHeight: 92) : null,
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
        child: tile,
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

  /// السؤال جوه فقاعة بيضا جنب الفانوس، كأنه هو اللي بيسأل.
  Widget _questionBubble(String q, TextTheme t,
          {required bool mascot, int word = -1}) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // الفانوس بينزل تحت مع التشجيع لما الطفل يجاوب.
          SizedBox(
            width: 64,
            height: 64,
            child: mascot
                ? const Mascot(size: 64, pose: MascotPose.explain)
                : null,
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
              child: ReadAlongText(q,
                  key: const Key('question_text'),
                  word: word,
                  style: t.headlineSmall),
            ),
          ),
        ],
      );

  /// خيارات الجُمل الطويلة (مواقف الأخلاق) تُعرض صفًّا عريضًا يلتفّ نصّه.
  static bool _isLong(LessonStep step) =>
      step.options.any((o) => o.runes.length > 8);

  static Widget _optionText(String o, {required bool long}) {
    final n = o.runes.length;
    if (!long && n <= 2) {
      return EmojiOrText(o,
          size: 52, style: const TextStyle(fontWeight: FontWeight.w700));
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

/// نجمة المكافأة بترنّ رنّة خفيفة لحظة ظهورها.
class _StarChime extends StatefulWidget {
  const _StarChime({required this.delayMs, required this.child});

  final int delayMs;
  final Widget child;

  @override
  State<_StarChime> createState() => _StarChimeState();
}

class _StarChimeState extends State<_StarChime> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (Sfx.silent) return;
    _t = Timer(
        Duration(milliseconds: widget.delayMs), () => Sfx.play(SfxSound.star));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
