import 'dart:async';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/feedback/sfx.dart';
import '../../core/widgets/badge_medal.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/from_the_start.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/paused_content.dart';
import '../../core/widgets/read_along_text.dart';
import '../../core/widgets/stars_won.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/course_session.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/co_play.dart';
import '../../domain/halfway.dart';
import '../../domain/lesson.dart';
import '../../domain/praise.dart';
import 'ayah_steps.dart';
import 'choose_step.dart';
import 'co_play_card.dart';
import 'game_steps.dart';
import 'lesson_backdrop.dart';
import 'meanings_view.dart';
import 'quran_hadith_steps.dart';
import 'step_voice.dart';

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
      return const PausedContentScreen.lesson();
    }
    final lesson = ref.watch(lessonProvider(lessonId));
    final String? section = lesson.maybeWhen(
        data: (l) => lessonArt(section: l.section, sourceType: l.sourceType),
        orElse: () => null);
    final named = switch (lesson.valueOrNull) {
      final l? when !l.textFreeForChild => l,
      _ => null,
    };
    return LessonBackdrop(
        section: section,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: named?.subtitle == null ? null : twoLineBar(context),
            title: named == null
                ? const SizedBox.shrink()
                : _LessonTitle(named.title, named.subtitle),
          ),
          body: lesson.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const NotRead(),
            data: (l) => WhenReady(
              data: [savedForChildProvider(Halfway.key)],
              child: _LessonRunner(lesson: l, review: review),
            ),
          ),
        ));
  }
}

/// عنوان الدرس وتحته سطره الثاني بخط أصغر؛ يصغر الطويل بدل أن يُقطع بـ«…».
class _LessonTitle extends StatelessWidget {
  const _LessonTitle(this.title, this.subtitle);

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
          if (subtitle case final s?) ...[
            // «حروفي 5» فوق «ظ ع غ ف»: لا تختلط نقطتا الياء بنقطة الغين.
            SizedBox(height: 5 * textGrowth(context)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(s,
                  style: TextStyle(
                      fontSize: 14,
                      height: 1.2,
                      color: AppColors.navy.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      );
}

class _LessonRunner extends ConsumerStatefulWidget {
  const _LessonRunner({required this.lesson, required this.review});

  final Lesson lesson;
  final bool review;

  @override
  ConsumerState<_LessonRunner> createState() => _LessonRunnerState();
}

class _LessonRunnerState extends ConsumerState<_LessonRunner>
    with StepVoice<_LessonRunner> {
  int _index = 0;
  int _repeats = 0;
  bool _playing = false;
  bool _heard = false;
  int _earned = 0;
  List<BadgeDef> _newBadges = const [];

  /// حُفظ الدرس، أو يُحفظ الآن. وما تعذّر حفظه يُعاد حين يغلق الطفل الدرس.
  bool _saved = false;

  /// الدرس يُحفظ الآن، وتُعرف نجومه وشاراته الجديدة، ثم تظهر المكافأة كلها مرة واحدة.
  bool _saving = false;
  final Set<int> _wrong = {};
  bool _solved = false;

  /// أخطاء الطفل في أسئلة الاختيار طول الدرس (بتتسجّل أول مرة يخلّصه بس).
  int _mistakes = 0;

  /// أين القارئ في سورة هذه الخطوة.
  int _ayah = 0;

  /// فُتح الدرس من حيث خرج منه الطفل اليوم، ولم يمضِ بعد: له أن يبدأه من أوله.
  bool _resumed = false;

  /// كم مرة أعاده من أوله.
  int _again = 0;

  late final _place = Halfway.lesson(widget.lesson.id, review: widget.review);

  LessonStep get _step => widget.lesson.steps[_index];

  @override
  LessonStep get shownStep => _step;

  bool get _textFree => widget.lesson.textFreeForChild;

  @override
  void initState() {
    super.initState();
    final kept = ref.read(savedForChildProvider(Halfway.key)).valueOrNull;
    final left = Halfway.decode(kept?.$2, DateTime.now()).of(_place);
    if (left != null && left.step < widget.lesson.steps.length - 1) {
      _resumed = left.step > 0 || left.ayah > 0;
      _index = left.step;
      _mistakes = left.mistakes;
      _ayah = left.ayah;
      _heard = _solved = left.done;
    }
    if (!_solved) readQuestionTo(widget.lesson.band);
  }

  /// إن خرج الآن أكمل من هنا. والدرس الذي بلغ نجومه انتهى.
  void _keep() => keepPlace(
      ref.app,
      _place,
      _step.type == StepType.reward
          ? null
          : Stop(_index,
              mistakes: _mistakes, ayah: _ayah, done: _heard || _solved));

  void _next() {
    hush();
    if (_index + 1 < widget.lesson.steps.length &&
        widget.lesson.steps[_index + 1].type != StepType.reward) {
      Sfx.play(SfxSound.step);
    }
    _open(_index + 1);
  }

  void _fromTheStart() {
    hush();
    _mistakes = 0;
    _again++;
    _open(0);
  }

  void _open(int index) {
    setState(() {
      _index = index;
      _resumed = false;
      _repeats = 0;
      _ayah = 0;
      _heard = false;
      _wrong.clear();
      _solved = false;
      if (_step.type == StepType.reward) {
        Sfx.play(SfxSound.cheer);
        _reward();
      }
    });
    _keep();
    readQuestionTo(widget.lesson.band);
  }

  /// تُفتح المكافأة بعد الحفظ، ولا ينتظر الطفل حفظًا تعثّر.
  Future<void> _reward() async {
    _saving = true;
    if (_textFree && !widget.review) {
      ref.read(toddlerSittingProvider.notifier).state++;
    }
    try {
      await _complete().timeout(WhenReady.usual, onTimeout: () {});
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _complete() async {
    if (_saved) return;
    _saved = true;
    // قد يخرج الطفل قبل أن ينتهي الحفظ، فيكمل بعده.
    final app = ref.app;
    try {
      await _save(app);
    } on DatabaseException {
      _saved = false;
    }
  }

  Future<void> _save(ProviderContainer app) async {
    final childId = app.read(selectedChildIdProvider);
    if (childId == null) return;
    // إعادة الدرس ومراجعته تزيدان نور سورته في «سماء حفظي» كأول مرة.
    unawaited(logHifzPractice(app, [
      for (final s in widget.lesson.steps)
        if (s.type == StepType.surah) s.surah
    ]));
    if (widget.review) {
      await app
          .read(reviewRepositoryProvider)
          .recordReview(childId, widget.lesson.id, remembered: true);
      app.invalidate(dueReviewProvider);
      app.read(syncServiceProvider)?.pushChildInBackground(childId);
      return;
    }
    final added = await app.read(progressRepositoryProvider).complete(
          childId: childId,
          lessonId: widget.lesson.id,
          stars: _step.stars,
          mistakes: _mistakes,
        );
    final child = await app.read(selectedChildProvider.future);
    final course = child == null
        ? const <CourseSession>[]
        : await app.read(sessionRepositoryProvider).forChild(child);
    final fresh = await app
        .read(badgeRepositoryProvider)
        .evaluate(childId, course: course);
    app.read(syncServiceProvider)?.pushChildInBackground(childId);
    // درس اليوم تمّ: لا داعي لتذكير اليوم، ونص الغد يذكر الحصة الجديدة.
    app.read(reminderServiceProvider).refresh();
    app.invalidate(familyChallengeProvider);
    app.invalidate(selectedChildProvider);
    app.invalidate(dueReviewProvider);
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
    _keep();
  }

  Future<void> _play() async {
    if (_playing) {
      // القطعة طويلة و«التالي» ظاهر من الأول، فلمسة ثانية تُسكت الراوي. أما
      // «استمع» و«ردّد» فيُسمعان إلى آخرهما.
      if (_step.type == StepType.read) hush();
      return;
    }
    setState(() => _playing = true);
    final stepAudio = _step.audio;
    final at = _index;
    // صوت الخطوة إن وُجد (درس طويل بعدة مقاطع)، وإلا صوت الدرس.
    await (stepAudio != null ? say(stepAudio) : audio.play(widget.lesson));
    if (!mounted) return;
    setState(() {
      _playing = false;
      // انتقل الطفل قبل أن ينتهي الصوت: لا يُحسب سماعًا للخطوة الجديدة.
      if (_index == at) _heard = true;
    });
    _keep();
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
              if (_resumed) ...[
                FromTheStart(onTap: _fromTheStart),
                const SizedBox(width: 8),
              ],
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
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon3D('star', size: 34),
            ],
          ),
        ),
        Expanded(
            key: ValueKey(_again),
            child: StepTransition(index: _index, child: _stepView())),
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
        return _read();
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
                  child: StarMark(won: i < _repeats, size: 40),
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
        return ChooseStepView(
          key: ValueKey('step_choose_$_index'),
          step: _step,
          textFree: _textFree,
          saying: saying,
          word: word,
          solved: _solved,
          wrong: _wrong,
          onListen: () => say(_step.audio!),
          onPick: _pick,
          below: _feedbackPanel(Theme.of(context).textTheme),
        );
      case StepType.surah:
        return SurahStepView(
          key: ValueKey('surah_$_index'),
          step: _step,
          textFree: widget.lesson.textFreeForChild,
          meanings: showsMeanings(widget.lesson.band),
          icon: widget.lesson.icon ?? '🎧',
          from: _ayah,
          onAyah: (i) {
            _ayah = i;
            _keep();
          },
          onDone: () {
            setState(() => _heard = true);
            _keep();
          },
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
        if (_saving) return const RewardBackdrop(child: SizedBox.shrink());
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
                    child: const StarMark(won: true, size: 64),
                  ),
                ),
            ],
          ),
          caption: _earned > 0
              ? '${praiseFor(widget.lesson.id)} +${displayDigits(_earned)}'
              : praiseFor(widget.lesson.id),
          won: _newBadges.isEmpty
              ? null
              : _NewBadges(_newBadges,
                  textFree: _textFree, delayMs: 150 * _step.stars + 350),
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
            onTap: () {
              // ربما صار لما لم يُحفظ مكان.
              _complete();
              context.canPop() ? context.pop() : context.go('/home');
            },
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
        color: onTap == null ? const Color(0xFF968F80) : AppColors.terracotta,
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

  /// صفحة بلا كلام طويل (استمع، ردّد، المكافأة): على الشاشة القصيرة تصغر كلها
  /// معًا فلا يختفي زرها تحت الشاشة.
  Widget _page({
    required String emoji,
    Widget? hero,
    Widget? button,
    Widget? progress,
    String? caption,
    Widget? won,
    Widget? next,
  }) =>
      SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: box.maxWidth,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      hero ?? EmojiOrText(emoji, size: 96),
                      const SizedBox(height: 24),
                      if (progress != null) ...[
                        progress,
                        const SizedBox(height: 24)
                      ],
                      if (caption != null) ...[
                        Text(caption,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 24),
                      ],
                      if (won != null) ...[won, const SizedBox(height: 24)],
                      if (button != null) ...[
                        button,
                        const SizedBox(height: 32)
                      ],
                      SizedBox(height: 72, child: next),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  /// قطعة قراءة: الفانوس يطلب قراءتها، وفوقه زر يسمّعها، و«التالي» ثابت أسفل
  /// الشاشة من الأول (الطفل يقدر يقرأ من غير ما يسمع).
  Widget _read() => SafeArea(
        child: Column(
          children: [
            Expanded(
              child: MoreBelow(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      QuestionBubble(
                        'اقرأ القطعة جيدًا، ثم أجب عن الأسئلة',
                        style: Theme.of(context).textTheme.titleLarge,
                        speaker: _step.audio == null
                            ? null
                            : Tactile(
                                tapKey: const Key('listen_button'),
                                color: AppColors.terracotta,
                                radius: 30,
                                depth: 4,
                                padding: const EdgeInsets.all(6),
                                onTap: _play,
                                child: Icon(
                                    _playing
                                        ? Icons.stop_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 32),
                              ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        key: const Key('read_passage'),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.gold, width: 2),
                        ),
                        child: ReadAlongText(
                          _step.prompt ?? '',
                          word: saying ? word : -1,
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                              fontSize: 24, height: 1.9, color: AppColors.navy),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Center(child: SizedBox(height: 72, child: _nextButton())),
            ),
          ],
        ),
      );

  /// اختار الطفل [i]: الخطأ يُعلَّم بلطف ويعيد المحاولة بلا خصم، والصحيح يفتح
  /// «التالي». [tile] موضع اختياره على الصفحة و[all] موضع الاختيارات كلها.
  void _pick(int i, BuildContext tile, BuildContext all) {
    // الطفل اختار: يسكت الصوت قبل نغمة الرد.
    hush();
    final right = i == _step.answer;
    setState(() {
      if (right) {
        _solved = true;
        Sfx.play(SfxSound.correct);
      } else {
        _wrong.add(i);
        _mistakes++;
        Sfx.play(SfxSound.wrong);
      }
    });
    _keep();
    // لوحة الرد تأخذ من أسفل الشاشة: بعد الخطأ تبقى الاختيارات ظاهرة فوقها،
    // وبعد الصواب الصحيحُ بعلامته.
    keepOnScreen(right ? tile : all);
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
                : WholeWords('أحسنت!',
                    style: t.headlineSmall!.copyWith(
                        color: const Color(0xFF2E7D32),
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
}

/// شارات نالها الطفل بهذا الدرس، تقفز بعد نجومه واحدة بعد أخرى. ولمن لا يقرأ
/// ([textFree]) ميدالية بلا اسم، ويقرؤه له قارئ الشاشة.
class _NewBadges extends StatelessWidget {
  const _NewBadges(this.badges,
      {required this.textFree, required this.delayMs});

  final List<BadgeDef> badges;
  final bool textFree;
  final int delayMs;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 20,
        runSpacing: 16,
        children: [
          for (final (i, badge) in badges.indexed)
            PopIn(
              key: Key('won_${badge.id}'),
              delayMs: delayMs + 300 * i,
              child: _StarChime(
                delayMs: delayMs + 300 * i + 200,
                child: Semantics(
                  label: 'شارة «${badge.title}»',
                  excludeSemantics: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BadgeMedal(badge, size: 84),
                      const SizedBox(height: 8),
                      if (!textFree)
                        Text('شارة «${badge.title}»',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 19,
                                fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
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
