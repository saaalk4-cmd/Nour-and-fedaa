import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/lesson.dart';
import '../../domain/level_check.dart';
import '../hifz/lantern.dart';
import '../lesson/choose_step.dart';
import '../lesson/lesson_backdrop.dart';
import '../lesson/step_voice.dart';
import 'onboarding_scaffold.dart';

/// اختبار فئة الطفل، والسور التي قال من قبل إنه يحفظها (عند إعادته). يُقرأ مرة:
/// لو تجدّدت بيانات الطفل وهو يجيب لبدأ الاختبار من أوله.
final _levelCheckProvider = screenData<(LevelCheck, Set<int>)?>((ref) async {
  final child = await ref.read(selectedChildProvider.future);
  if (child == null) return null;
  final repo = ref.watch(placementRepositoryProvider);
  final check = await repo.checkFor(child.band());
  return check == null ? null : (check, (await repo.of(child.id)).surahs);
});

/// «اختبار المستوى»: يختار الطفل السور التي يحفظها، ثم أسئلة قليلة من دروس
/// التطبيق بصوتها، بلا صح أو خطأ ولا درجات.
class LevelCheckScreen extends ConsumerWidget {
  const LevelCheckScreen({super.key, this.returnTo});

  /// إلى أين نعود بعد الانتهاء (null = إكمال رحلة التسجيل).
  final String? returnTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void done() => context.go(returnTo ?? '/onboarding/ready');
    return ref.watch(_levelCheckProvider).when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, __) => _FromTheStart(onNext: done),
          data: (loaded) => loaded == null
              ? _FromTheStart(onNext: done)
              : _Check(
                  check: loaded.$1,
                  known: loaded.$2,
                  onDone: done,
                  onLeave: returnTo == null
                      ? null
                      : () => context.canPop() ? context.pop() : done(),
                ),
        );
  }
}

/// لا اختبار لهذه الفئة، أو تعذّر فتحه: لا يقف التسجيل.
class _FromTheStart extends StatelessWidget {
  const _FromTheStart({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => OnboardingScaffold(
        title: 'سنبدأ من البداية',
        child: Column(children: [
          const Spacer(),
          GoldButton(label: 'متابعة', onPressed: onNext),
        ]),
      );
}

class _Check extends ConsumerStatefulWidget {
  const _Check({
    required this.check,
    required this.known,
    required this.onDone,
    required this.onLeave,
  });

  final LevelCheck check;
  final Set<int> known;
  final VoidCallback onDone;

  /// خروج بلا حفظ (null في التسجيل: «تخطَّ الآن» في الشاشة قبلها).
  final VoidCallback? onLeave;

  @override
  ConsumerState<_Check> createState() => _CheckState();
}

class _CheckState extends ConsumerState<_Check> with StepVoice<_Check> {
  late final Set<int> _known = {...widget.known};
  bool _surahsDone = false;
  final Map<int, int?> _answers = {};

  /// السؤال المعروض. يبقى الأخير ظاهرًا وقت الحفظ.
  late int _at = widget.check.next(const {})!;
  bool _saving = false;

  /// لمسة ثانية سريعة لا تُحسب إجابة للسؤال الذي ظهر للتو تحت الإصبع.
  Timer? _settling;

  @override
  LessonStep? get shownStep =>
      _surahsDone ? widget.check.questions[_at].step : null;

  @override
  void dispose() {
    _settling?.cancel();
    super.dispose();
  }

  void _settle() {
    _settling?.cancel();
    _settling =
        Timer(const Duration(milliseconds: 450), () => _settling = null);
  }

  void _surahsPicked() {
    setState(() => _surahsDone = true);
    _settle();
    readQuestionTo(widget.check.band);
  }

  /// [option] خيار الطفل، أو null إن قال «لا أعرف».
  void _answer(int? option) {
    if (_settling != null || _saving) return;
    hush();
    _answers[_at] = option;
    final next = widget.check.next(_answers);
    if (next == null) {
      _finish();
      return;
    }
    Sfx.play(SfxSound.step);
    setState(() => _at = next);
    _settle();
    readQuestionTo(widget.check.band);
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final app = ref.app;
    try {
      final id = app.read(selectedChildIdProvider);
      if (id != null) {
        await app
            .read(placementRepositoryProvider)
            .save(id, widget.check.placement(_answers, _known));
        app.invalidate(selectedChildProvider); // الرئيسية تحته عند إعادته
        app.read(syncServiceProvider)?.pushChildInBackground(id);
      }
    } catch (_) {/* لم تُحفظ النتيجة: يبدأ الطفل من أول الدروس، ولا يقف هنا */}
    if (mounted) widget.onDone();
  }

  /// ما مضى من الاختبار. يقفز للأمام حين يقف مسار، ولا يرجع أبدًا.
  double get _progress {
    final done = _answers.length + (_surahsDone ? 1 : 0);
    final left = widget.check.left(_answers) + (_surahsDone ? 0 : 1);
    return done / (done + left);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor:
            _surahsDone ? AppColors.cream : NightSky.gradient.colors.last,
        body: StepTransition(
          index: _surahsDone ? 1 : 0,
          child: _surahsDone ? _questions() : _surahs(),
        ),
      );

  Widget _top({required bool dark}) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Row(
          children: [
            Expanded(
              child: GlossyBar(
                key: const Key('check_progress'),
                value: _progress,
                height: 16,
                color: dark ? AppColors.gold : AppColors.deepGold,
                track: dark ? AppColors.trackOnDark : AppColors.track,
              ),
            ),
            if (widget.onLeave case final leave?)
              IconButton(
                key: const Key('leave_check'),
                tooltip: 'خروج بلا حفظ',
                color: dark ? AppColors.cream : AppColors.navy,
                onPressed: leave,
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
      );

  Widget _surahs() => NightSky(
        child: SafeArea(
          child: Column(
            children: [
              _top(dark: true),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Column(
                  children: [
                    Text('أيّ هذه السور تحفظها؟',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppColors.cream,
                            fontSize: 26,
                            height: 1.3,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 4),
                    Text('المس فانوس كل سورة تحفظها كاملة، فنبدأ بما بعدها',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Color(0xFFD5DCF5),
                            fontSize: 16,
                            height: 1.4)),
                  ],
                ),
              ),
              Expanded(
                child: _SurahLanterns(
                  lessons: widget.check.surahs,
                  known: _known,
                  onTap: (l) => setState(() => _known.containsAll(l.surahs)
                      ? _known.removeAll(l.surahs)
                      : _known.addAll(l.surahs)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: GoldButton(
                    key: const Key('surahs_next'),
                    label: widget.check.surahs
                            .any((l) => _known.containsAll(l.surahs))
                        ? 'التالي'
                        : 'لا أحفظ أيًّا منها بعد',
                    onPressed: _surahsPicked,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _questions() => LessonBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              _top(dark: false),
              Expanded(
                child: StepTransition(
                  index: _at,
                  child: ChooseStepView(
                    key: ValueKey('level_question_$_at'),
                    step: widget.check.questions[_at].step,
                    saying: saying,
                    word: word,
                    onListen: () =>
                        say(widget.check.questions[_at].step.audio!),
                    onPick: (i, _, __) => _answer(i),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextButton.icon(
                  key: const Key('skip_question'),
                  onPressed: () => _answer(null),
                  icon: const ExcludeSemantics(
                      child: EmojiOrText('🤔', size: 24)),
                  label: const Text('لا أعرف بعد',
                      style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      );
}

/// سور القسم بترتيبها، كل سورة فانوس ينوّر حين يختارها الطفل.
class _SurahLanterns extends StatelessWidget {
  const _SurahLanterns({
    required this.lessons,
    required this.known,
    required this.onTap,
  });

  final List<Lesson> lessons;
  final Set<int> known;
  final ValueChanged<Lesson> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final big = MediaQuery.textScalerOf(context).scale(10) > 13;
        final width = min(box.maxWidth, 640.0) - 16;
        final per = width >= 540
            ? 6
            : big
                ? 3
                : 4;
        final rows = (lessons.length / per).ceil();
        // تحت كل فانوس اسمه.
        final name = big ? 44.0 : 34.0;
        // على قدّ الشاشة: كلها أمام الطفل، فلا تفوته سورة تحت.
        final lantern = ((box.maxHeight / rows - name) / SurahLantern.ratio)
            .clamp(32.0, min(64.0, width / per * 0.62))
            .toDouble();
        return MoreBelow(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final l in lessons)
                      SizedBox(
                        width: width / per,
                        child: _tile(l, lantern, name),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      });

  Widget _tile(Lesson l, double lantern, double name) {
    final on = known.containsAll(l.surahs);
    return Semantics(
      container: true,
      button: true,
      checked: on,
      label: 'سورة ${l.title}',
      child: Bouncy(
        child: GestureDetector(
          key: Key('know_${l.surahs.first}'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Sfx.play(SfxSound.tap);
            onTap(l);
          },
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SurahLantern(glow: on ? 1 : 0, width: lantern),
                SizedBox(
                  height: name,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(l.title,
                        style: TextStyle(
                            color:
                                on ? AppColors.gold : const Color(0xFFD5DCF5),
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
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
