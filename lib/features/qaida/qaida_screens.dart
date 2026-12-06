import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/qaida.dart';

const _orange = Color(0xFFD9733B);

String qaidaKey(int childId) => 'qaida_$childId';

final qaidaProgressProvider =
    FutureProvider.autoDispose<QaidaProgress>((ref) async {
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
              Icon(Icons.chevron_left_rounded, color: Colors.white, size: 34),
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
    final p =
        ref.watch(qaidaProgressProvider).valueOrNull ?? const QaidaProgress({});
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _orange,
        foregroundColor: Colors.white,
        title: const Text('القاعدة'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'نتعلّم القراءة خطوة بخطوة. أتقن المرحلة (٨٠٪ أو أكثر) لتفتح التي بعدها.',
            style: TextStyle(
                color: AppColors.navy.withValues(alpha: 0.75),
                fontSize: 16,
                height: 1.6,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          for (final s in QaidaStage.values) ...[
            _StageTile(stage: s, progress: p),
            if (s != QaidaStage.values.last)
              const Center(
                  child: Icon(Icons.arrow_downward_rounded,
                      color: _orange, size: 30)),
          ],
        ],
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile({required this.stage, required this.progress});

  final QaidaStage stage;
  final QaidaProgress progress;

  @override
  Widget build(BuildContext context) {
    final open = progress.unlocked(stage);
    final done = progress.mastered(stage);
    final best = (progress.bestOf(stage) * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Opacity(
        opacity: open ? 1 : 0.5,
        child: Tactile(
          tapKey: Key('qaida_stage_${stage.name}'),
          color: open ? Colors.white : const Color(0xFFE9E3D6),
          gradient: false,
          border: _orange.withValues(alpha: 0.4),
          onTap: open ? () => context.push('/qaida/${stage.name}') : null,
          child: Row(
            children: [
              SizedBox(
                width: 56,
                child: Text(stage.icon,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 34, color: _orange)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'المرحلة ${toArabicDigits(stage.index + 1)}: ${stage.title}',
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      !open
                          ? 'أتقن المرحلة السابقة أولًا'
                          : best == 0
                              ? 'ابدأ الآن'
                              : 'أفضل نتيجة: ${toArabicDigits(best)}٪',
                      key: Key('qaida_status_${stage.name}'),
                      style: TextStyle(
                          color: AppColors.navy.withValues(alpha: 0.65),
                          fontSize: 15,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Icon(
                done
                    ? Icons.verified_rounded
                    : open
                        ? Icons.play_circle_fill_rounded
                        : Icons.lock_rounded,
                color: done ? const Color(0xFF2E7D32) : _orange,
                size: 34,
              ),
            ],
          ),
        ),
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
  late final List<QaidaQuestion> _qs =
      buildQaidaRound(widget.stage, seed: widget.seed);
  int _i = 0;
  int _correct = 0;
  int? _picked;
  bool? _mastered;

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
    final id = ref.read(selectedChildIdProvider);
    final mastered = _correct / _qs.length >= qaidaMastery;
    if (id != null) {
      final repo = ref.read(settingsRepositoryProvider);
      final p = QaidaProgress.decode(await repo.read(qaidaKey(id)))
          .record(widget.stage, _correct, _qs.length);
      await repo.write(qaidaKey(id), p.encode());
      ref.invalidate(qaidaProgressProvider);
    }
    if (mastered) Sfx.play(SfxSound.cheer);
    if (mounted) setState(() => _mastered = mastered);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.cream,
        appBar: AppBar(
          backgroundColor: _orange,
          foregroundColor: Colors.white,
          title: Text(widget.stage.title),
        ),
        body: _mastered != null ? _result() : _question(_qs[_i]),
      );

  Widget _question(QaidaQuestion q) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              key: ValueKey('qaida_page_$_i'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              children: [
                LinearProgressIndicator(
                  value: (_i + 1) / _qs.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: _orange.withValues(alpha: 0.2),
                  color: _orange,
                ),
                const SizedBox(height: 14),
                Text(q.instruction,
                    key: const Key('qaida_instruction'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 21,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                        color: _orange.withValues(alpha: 0.4), width: 2),
                  ),
                  child: Text(q.prompt,
                      key: const Key('qaida_prompt'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 64,
                          height: 1.6,
                          color: AppColors.navy,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final (j, o) in q.options.indexed) ...[
                      if (j > 0) const SizedBox(width: 10),
                      Expanded(
                        child: Tactile(
                          tapKey: Key('qaida_option_$j'),
                          color: _color(q, j),
                          gradient: false,
                          sound: false,
                          radius: 20,
                          depth: 5,
                          border: _orange.withValues(alpha: 0.35),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 14),
                          onTap: () => _pick(j),
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(o,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: o.length <= 6 ? 40 : 18,
                                    height: 1.5,
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (_picked != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: FilledButton(
                key: const Key('qaida_next'),
                style: FilledButton.styleFrom(
                    backgroundColor: _orange,
                    minimumSize: const Size.fromHeight(56)),
                onPressed: _next,
                child: Text(_picked == q.answer ? 'أحسنت! التالي' : 'التالي',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }

  Color _color(QaidaQuestion q, int j) {
    if (_picked == null) return Colors.white;
    if (j == q.answer) return const Color(0xFFC8E6C9);
    if (j == _picked) return const Color(0xFFFFCDD2);
    return Colors.white;
  }

  Widget _result() {
    final ok = _mastered!;
    final last = widget.stage == QaidaStage.values.last;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Mascot(size: 140, pose: ok ? MascotPose.cheer : MascotPose.think),
            const SizedBox(height: 12),
            Text('${toArabicDigits(_correct)} من ${toArabicDigits(_qs.length)}',
                key: const Key('qaida_score'),
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 34,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              ok
                  ? last
                      ? 'رائع! أتقنت القاعدة كلها، أصبحت تقرأ الكلمات بنفسك'
                      : 'أتقنت هذه المرحلة! فُتحت المرحلة التالية'
                  : 'قربت! حاول مرة أخرى لتصل إلى ٨٠٪',
              key: const Key('qaida_verdict'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 19,
                  height: 1.6,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('qaida_done'),
              style: FilledButton.styleFrom(
                  backgroundColor: _orange, minimumSize: const Size(200, 54)),
              onPressed: () => context.pop(),
              child: const Text('تم',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
