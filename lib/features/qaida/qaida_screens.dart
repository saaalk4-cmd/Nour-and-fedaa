import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/qaida.dart';

const _orange = AppColors.orange;

String qaidaKey(int childId) => 'qaida_$childId';

final qaidaProgressProvider = screenData<QaidaProgress>((ref) async {
  final id = ref.watch(selectedChildIdProvider);
  if (id == null) return const QaidaProgress({});
  return QaidaProgress.decode(
      await ref.watch(settingsRepositoryProvider).read(qaidaKey(id)));
});

/// مدخل «القاعدة» في قسم العربية.
class QaidaEntryTile extends StatelessWidget {
  const QaidaEntryTile({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Tactile(
          tapKey: const Key('open_qaida'),
          color: _orange,
          onTap: () => context.push('/qaida'),
          child: const Row(
            children: [
              Text('أ ب', style: TextStyle(fontSize: 34, color: Colors.white)),
              SizedBox(width: 12),
              Expanded(
                child: Text('القاعدة: أقرأ خطوة بخطوة',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800)),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.white, size: 34),
            ],
          ),
        ),
      );
}

/// خريطة المسار: ثلاث مراحل، كل واحدة تُفتح بإتقان التي قبلها.
class QaidaScreen extends ConsumerWidget {
  const QaidaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kept = ref.watch(qaidaProgressProvider);
    final p = kept.valueOrNull ?? const QaidaProgress({});
    final mastered = QaidaStage.values.where(p.mastered).length;
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: const Text('القاعدة'),
      ),
      body: kept.hasError
          ? const NotRead()
          : WhenReady(
              data: [qaidaProgressProvider],
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24)
                    .clearOfSystemBar(context),
                children: [
                  _MapHeader(
                      mastered: mastered, total: QaidaStage.values.length),
                  const SizedBox(height: 18),
                  for (final s in QaidaStage.values) ...[
                    _StageTile(stage: s, progress: p),
                    if (s != QaidaStage.values.last)
                      _PathDots(lit: p.mastered(s)),
                  ],
                ],
              )),
    );
  }
}

class _MapHeader extends StatelessWidget {
  const _MapHeader({required this.mastered, required this.total});

  final int mastered;
  final int total;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [_orange, shade(_orange, -0.06)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
                color: _orange.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          children: [
            // إطار الفانوس قريب من لون البطاقة: قرص أبيض يبيّنه.
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const Mascot(size: 66, pose: MascotPose.explain),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('نتعلّم القراءة خطوة بخطوة',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                      'أجب صحيحًا عن ${displayDigits(qaidaNeeded)} من '
                      '${displayDigits(qaidaRound)} لتُفتح المرحلة التالية',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: GlossyBar(
                            value: total == 0 ? 0 : mastered / total,
                            color: Colors.white,
                            track: AppColors.trackOnColor),
                      ),
                      const SizedBox(width: 8),
                      Text('${displayDigits(mastered)}/${displayDigits(total)}',
                          key: const Key('qaida_mastered'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

/// نقاط الطريق بين مرحلتين: تضيء حين تُتقن المرحلة التي قبلها.
class _PathDots extends StatelessWidget {
  const _PathDots({required this.lit});

  final bool lit;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: lit ? AppColors.leaf : _orange.withValues(alpha: 0.3),
                ),
              ),
          ],
        ),
      );
}

class _StageTile extends StatelessWidget {
  const _StageTile({required this.stage, required this.progress});

  final QaidaStage stage;
  final QaidaProgress progress;

  @override
  Widget build(BuildContext context) {
    final open = progress.unlocked(stage);
    final done = progress.mastered(stage);
    final best = (progress.bestOf(stage) * qaidaRound).round();
    final tone = done
        ? AppColors.leaf
        : open
            ? _orange
            : AppColors.locked;
    return Tactile(
      tapKey: Key('qaida_stage_${stage.name}'),
      color: open ? Colors.white : const Color(0xFFEDE6D8),
      gradient: false,
      radius: 24,
      border: done
          ? AppColors.leaf
          : open
              ? _orange.withValues(alpha: 0.45)
              : const Color(0xFFDCD3C2),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      onTap: open ? () => context.push('/qaida/${stage.name}') : null,
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: open
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [tone, shade(tone, -0.08)])
                  : null,
              color: open ? null : const Color(0xFFE0D8C8),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: open
                  ? [
                      BoxShadow(
                          color: tone.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3)),
                    ]
                  : null,
            ),
            child: open
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: EmojiOrText(stage.icon,
                        size: 30,
                        style: const TextStyle(
                            fontSize: 30,
                            color: Colors.white,
                            fontWeight: FontWeight.w800)))
                : const Icon(Icons.lock_rounded,
                    color: AppColors.locked, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('المرحلة ${displayDigits(stage.index + 1)}',
                    style: TextStyle(
                        color: tone,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
                Text(stage.title,
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: open ? 1 : 0.6),
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                if (open && best > 0) ...[
                  const SizedBox(height: 6),
                  GlossyBar(
                      value: best / qaidaRound,
                      height: 9,
                      color: done ? AppColors.leaf : _orange),
                ],
                const SizedBox(height: 4),
                Text(
                  !open
                      ? 'أتقن المرحلة السابقة أولًا'
                      : best == 0
                          ? 'ابدأ الآن'
                          : 'أفضل نتيجة: ${displayDigits(best)} من '
                              '${displayDigits(qaidaRound)}',
                  key: Key('qaida_status_${stage.name}'),
                  style: TextStyle(
                      color: AppColors.navy.withValues(alpha: 0.65),
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            done
                ? Icons.verified_rounded
                : open
                    ? Icons.play_circle_fill_rounded
                    : Icons.lock_outline_rounded,
            color: done
                ? const Color(0xFF2E7D32)
                : open
                    ? _orange
                    : AppColors.locked,
            size: 36,
          ),
        ],
      ),
    );
  }
}

/// جولة من ثمانية أسئلة في مرحلة واحدة.
class QaidaRoundScreen extends ConsumerStatefulWidget {
  const QaidaRoundScreen({super.key, required this.stage, this.seed});

  final QaidaStage stage;

  /// للاختبارات فقط: أسئلة ثابتة.
  final int? seed;

  @override
  ConsumerState<QaidaRoundScreen> createState() => _RoundState();
}

class _RoundState extends ConsumerState<QaidaRoundScreen> {
  var _attempt = 0;
  late List<QaidaQuestion> _qs = _deal();
  int _i = 0;
  int _correct = 0;
  int? _picked;
  bool? _mastered;

  List<QaidaQuestion> _deal() => buildQaidaRound(widget.stage,
      seed: widget.seed == null ? null : widget.seed! + _attempt);

  void _pick(int j) {
    if (_picked != null) return;
    final ok = j == _qs[_i].answer;
    Sfx.play(ok ? SfxSound.correct : SfxSound.wrong);
    setState(() {
      _picked = j;
      if (ok) _correct++;
    });
  }

  Future<void> _next() async {
    if (_i + 1 < _qs.length) {
      setState(() {
        _i++;
        _picked = null;
      });
      return;
    }
    final app = ref.app;
    final id = app.read(selectedChildIdProvider);
    final mastered = _correct / _qs.length >= qaidaMastery;
    if (id != null) {
      try {
        final repo = app.read(settingsRepositoryProvider);
        final p = QaidaProgress.decode(await repo.read(qaidaKey(id)))
            .record(widget.stage, _correct, _qs.length);
        await repo.write(qaidaKey(id), p.encode());
        app.invalidate(qaidaProgressProvider);
      } on DatabaseException {/* لم تُحفظ نتيجته، ويراها على كل حال */}
    }
    if (mastered) Sfx.play(SfxSound.cheer);
    if (mounted) setState(() => _mastered = mastered);
  }

  void _retry() => setState(() {
        _attempt++;
        _qs = _deal();
        _i = 0;
        _correct = 0;
        _picked = null;
        _mastered = null;
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.cream,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.navy,
          title: Text(widget.stage.title),
        ),
        body: _mastered != null ? _result() : _question(_qs[_i]),
      );

  /// خط الاختيارات المكتوبة، كلها بحجم واحد: في سطر على قدّ البلاطة ([width]
  /// داخلها)، أو في سطرين إن ضاق عنها.
  TextStyle _wordsStyle(
          BuildContext context, List<String> options, double width) =>
      options
          .map((o) => nameStyle(context, o, _Option.words, width))
          .reduce((a, b) => a.fontSize! < b.fontSize! ? a : b);

  Widget _question(QaidaQuestion q) {
    final picked = _picked != null;
    final right = picked && _picked == q.answer;
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: GlossyBar(
                      value: (_i + (picked ? 1 : 0)) / _qs.length,
                      color: _orange),
                ),
                const SizedBox(width: 10),
                Text('${displayDigits(_i + 1)}/${displayDigits(_qs.length)}',
                    key: const Key('qaida_counter'),
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                key: ValueKey('qaida_page_$_i'),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: math.max(0, box.maxHeight - 22)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Coach(
                        pose: !picked
                            ? MascotPose.point
                            : right
                                ? MascotPose.cheer
                                : MascotPose.think,
                        good: right,
                        child: !picked
                            ? Text(q.instruction,
                                key: const Key('qaida_instruction'),
                                style: _coachStyle)
                            : Text(
                                right
                                    ? 'أحسنت!'
                                    : 'الإجابة الصحيحة باللون الأخضر',
                                key: const Key('qaida_feedback'),
                                style: _coachStyle.copyWith(
                                    color: right
                                        ? const Color(0xFF2E7D32)
                                        : AppColors.navy)),
                      ),
                      const SizedBox(height: 16),
                      ConfettiBurst(
                        key: ValueKey('qaida_ok_${_i}_$right'),
                        play: right,
                        count: 26,
                        child: PopIn(
                          key: ValueKey('qaida_prompt_$_i'),
                          child: _PromptCard(
                              text: q.prompt,
                              round: [for (final q in _qs) q.prompt]),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          for (final (j, o) in q.options.indexed) ...[
                            if (j > 0) const SizedBox(width: 10),
                            Expanded(
                              child: _Option(
                                index: j,
                                text: o,
                                style: _wordsStyle(
                                    context,
                                    q.options,
                                    (box.maxWidth - 40 + 10) /
                                            q.options.length -
                                        10 -
                                        _Option.around),
                                state: !picked
                                    ? _OptionState.idle
                                    : j == q.answer
                                        ? _OptionState.right
                                        : j == _picked
                                            ? _OptionState.wrong
                                            : _OptionState.faded,
                                onTap: () => _pick(j),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (picked)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: PopIn(
                child: Tactile(
                  tapKey: const Key('qaida_next'),
                  color: right ? AppColors.leaf : _orange,
                  radius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  onTap: _next,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                          _i + 1 == _qs.length
                              ? 'النتيجة'
                              : right
                                  ? 'أحسنت! التالي'
                                  : 'التالي',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded,
                          color: Colors.white, size: 26),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _result() {
    final ok = _mastered!;
    final i = widget.stage.index;
    final next =
        i + 1 < QaidaStage.values.length ? QaidaStage.values[i + 1] : null;
    final ratio = _qs.isEmpty ? 0.0 : _correct / _qs.length;
    return ConfettiBurst(
      play: ok,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Mascot(size: 130, pose: ok ? MascotPose.cheer : MascotPose.think),
              const SizedBox(height: 12),
              SizedBox(
                width: 150,
                height: 150,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: ratio),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => CircularProgressIndicator(
                        value: v,
                        strokeWidth: 14,
                        strokeCap: StrokeCap.round,
                        backgroundColor: AppColors.track,
                        color: ok ? AppColors.leaf : _orange,
                      ),
                    ),
                    Center(
                      child: SizedBox(
                        width: 104,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                              '${displayDigits(_correct)} من ${displayDigits(_qs.length)}',
                              key: const Key('qaida_score'),
                              style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                ok
                    ? next == null
                        ? 'رائع! أتقنت القاعدة كلها، أصبحت تقرأ الكلمات بنفسك'
                        : 'أتقنت هذه المرحلة! فُتحت المرحلة التالية'
                    : '${ratio < 0.5 ? 'لا بأس!' : 'اقتربت!'} حاول مرة أخرى '
                        'لتصل إلى ${displayDigits(qaidaNeeded)} من '
                        '${displayDigits(qaidaRound)}',
                key: const Key('qaida_verdict'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 19,
                    height: 1.6,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 20),
              if (!ok)
                _ResultButton(
                  tapKey: const Key('qaida_retry'),
                  label: 'حاول مرة أخرى',
                  icon: Icons.refresh_rounded,
                  color: _orange,
                  onTap: _retry,
                )
              else if (next != null)
                _ResultButton(
                  tapKey: const Key('qaida_next_stage'),
                  label: 'المرحلة التالية: ${next.title}',
                  icon: Icons.arrow_forward_rounded,
                  color: AppColors.leaf,
                  onTap: () => context.pushReplacement('/qaida/${next.name}'),
                ),
              const SizedBox(height: 10),
              TextButton(
                key: const Key('qaida_done'),
                onPressed: () => context.pop(),
                child: const Text('العودة إلى المراحل',
                    style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _coachStyle = TextStyle(
    color: AppColors.navy,
    fontSize: 19,
    height: 1.5,
    fontWeight: FontWeight.w800);

/// الفانوس يشرح المطلوب، ثم يفرح أو يفكّر بعد الإجابة.
class _Coach extends StatelessWidget {
  const _Coach({required this.pose, required this.good, required this.child});

  final MascotPose pose;
  final bool good;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Mascot(key: ValueKey(pose), size: 66, pose: pose),
          const SizedBox(width: 8),
          Flexible(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: good ? const Color(0xFFE3F6DC) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: good ? AppColors.leaf : const Color(0xFFEFE4CC),
                    width: 2),
              ),
              child: child,
            ),
          ),
        ],
      );
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({required this.text, required this.round});

  final String text;

  /// ما يُعرض في الجولة كلها: فيها مكان تشكيله، وتبقى بارتفاع واحد في أسئلتها.
  final List<String> round;

  static const _style = TextStyle(
      fontSize: 84,
      height: 1.5,
      color: AppColors.navy,
      fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [shade(_orange, 0.18), _orange],
          ),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
                color: _orange.withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 6)),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          // على هاتف قصير يصغر الحرف قليلًا، فتبقى الاختيارات كلها تحته.
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: roomForMarks(context, round, _style, 6),
              child: Text(text,
                  key: const Key('qaida_prompt'),
                  textAlign: TextAlign.center,
                  style: _style),
            ),
          ),
        ),
      );
}

enum _OptionState { idle, right, wrong, faded }

class _Option extends StatelessWidget {
  const _Option({
    required this.index,
    required this.text,
    required this.style,
    required this.state,
    required this.onTap,
  });

  /// خط الكلام إن وسعته البلاطة.
  static const words = TextStyle(
      fontSize: 22,
      height: 1.45,
      color: AppColors.navy,
      fontWeight: FontWeight.w700);

  /// ما على جانبي ما في البلاطة: الفراغ والحدّ.
  static const around = 2 * (_side + 1.5);
  static const _side = 6.0;

  final int index;
  final String text;

  /// خط الكلام في الاختيارات كلها.
  final TextStyle style;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fill, edge) = switch (state) {
      _OptionState.right => (const Color(0xFFDDF3D4), AppColors.leaf),
      _OptionState.wrong => (const Color(0xFFFFDCD6), const Color(0xFFE0614F)),
      _OptionState.faded => (const Color(0xFFF7F2E8), const Color(0xFFE8DECB)),
      _OptionState.idle => (Colors.white, _orange.withValues(alpha: 0.35)),
    };
    final short = text.characters.length <= 6;
    return _Shake(
      play: state == _OptionState.wrong,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Opacity(
            opacity: state == _OptionState.faded ? 0.6 : 1,
            child: Tactile(
              tapKey: Key('qaida_option_$index'),
              color: fill,
              gradient: false,
              sound: false,
              radius: 22,
              depth: 6,
              border: edge,
              padding:
                  const EdgeInsets.symmetric(horizontal: _side, vertical: 16),
              onTap: onTap,
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                    minHeight: short ? 70 : 56,
                    maxHeight: short ? 70 : double.infinity),
                alignment: Alignment.center,
                child: short
                    // شكل الحرف كبير، ومكانه ثابت.
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(text, style: words.copyWith(fontSize: 46)))
                    : Text(text, textAlign: TextAlign.center, style: style),
              ),
            ),
          ),
          if (state == _OptionState.right || state == _OptionState.wrong)
            PositionedDirectional(
              top: -9,
              end: -6,
              child: PopIn(
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: edge,
                  child: Icon(
                      state == _OptionState.right
                          ? Icons.check_rounded
                          : Icons.close_rounded,
                      size: 19,
                      color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// هزّة خفيفة للإجابة الخاطئة (تُلغى مع «تقليل الحركة»).
class _Shake extends StatelessWidget {
  const _Shake({required this.play, required this.child});

  final bool play;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!play || reduce) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (_, v, c) => Transform.translate(
        offset: Offset(math.sin(v * math.pi * 6) * 7 * (1 - v), 0),
        child: c,
      ),
      child: child,
    );
  }
}

class _ResultButton extends StatelessWidget {
  const _ResultButton({
    required this.tapKey,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final Key tapKey;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Tactile(
          tapKey: tapKey,
          color: color,
          radius: 22,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              Icon(icon, color: Colors.white, size: 26),
            ],
          ),
        ),
      );
}
