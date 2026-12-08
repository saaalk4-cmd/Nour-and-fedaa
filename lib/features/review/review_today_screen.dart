import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/lesson.dart';
import '../../domain/next_ayah_quiz.dart';

const _teal = Color(0xFF2E8B83);

/// درس مستحق للمراجعة اليوم، مع رقم سورته إن كان درس حفظ.
typedef DueItem = ({Lesson lesson, int? surah});

int? surahOf(Lesson l) {
  for (final s in l.steps) {
    if (s.type == StepType.surah && s.surah > 0) return s.surah;
  }
  return null;
}

/// قائمة «مراجعة اليوم» للطفل المختار: الدروس المستحقة حسب التكرار المتباعد.
final reviewTodayProvider =
    FutureProvider.autoDispose<List<DueItem>>((ref) async {
  final ids = await ref.watch(dueReviewProvider.future);
  final out = <DueItem>[];
  for (final id in ids) {
    try {
      final l = await ref.watch(lessonProvider(id).future);
      out.add((lesson: l, surah: surahOf(l)));
    } catch (_) {
      // درس حُذف من المنهج: نتجاهله.
    }
  }
  return out;
});

/// بطاقة الرئيسية (8 سنوات فأكثر): تظهر فقط حين توجد مراجعة مستحقة.
class ReviewTodayCard extends ConsumerWidget {
  const ReviewTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(reviewTodayProvider).valueOrNull ?? const [];
    if (due.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Tactile(
        tapKey: const Key('open_review_today'),
        color: _teal,
        onTap: () => context.push('/review'),
        child: Row(
          children: [
            EmojiOrText('🔁', size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مراجعة اليوم',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800)),
                  Text(
                    due.length == 1
                        ? 'درس واحد ينتظرك حتى لا تنساه'
                        : '${displayDigits(due.length)} دروس تنتظرك حتى لا تنساها',
                    key: const Key('review_today_count'),
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: Colors.white, size: 30),
          ],
        ),
      ),
    );
  }
}

/// شاشة «مراجعة اليوم»: كل درس مستحق؛ دروس الحفظ تُراجَع بلعبة «أكمل الآية».
class ReviewTodayScreen extends ConsumerWidget {
  const ReviewTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(reviewTodayProvider);
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: const Text('مراجعة اليوم'),
      ),
      body: due.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر التحميل\n$e')),
        data: (list) => list.isEmpty
            ? const _AllDone()
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Text(
                    'نراجع ما تعلّمناه في أيام متباعدة: بعد يوم، ثم 3 أيام، ثم أسبوع، ثم أسبوعين، ثم شهر. هكذا يبقى في الذاكرة.',
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.75),
                        fontSize: 16,
                        height: 1.6,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  for (final (i, d) in list.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Tactile(
                        tapKey: Key('review_item_$i'),
                        color: Colors.white,
                        gradient: false,
                        border: _teal.withValues(alpha: 0.4),
                        onTap: () => d.surah != null
                            ? context.push(
                                '/review/quiz/${d.surah}?lesson=${d.lesson.id}')
                            : context.push('/lesson/${d.lesson.id}?review=1'),
                        child: Row(
                          children: [
                            Text(
                                d.lesson.icon ?? (d.surah != null ? '📖' : '⭐'),
                                style: const TextStyle(fontSize: 32)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(d.lesson.title,
                                      style: const TextStyle(
                                          color: AppColors.navy,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800)),
                                  Text(
                                      d.surah != null
                                          ? 'لعبة «أكمل الآية»'
                                          : 'أعد الدرس سريعًا',
                                      style: TextStyle(
                                          color: _teal,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_left,
                                color: _teal, size: 28),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  const _AllDone();

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Mascot(size: 150, pose: MascotPose.cheer),
            SizedBox(height: 12),
            Text('لا مراجعة اليوم، أحسنت!',
                key: Key('review_all_done'),
                style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

/// لعبة «أكمل الآية»: تُعرض آية من السورة، ويختار الطفل الآية التالية.
/// النجاح بنسبة 80% يرفع السورة صندوقًا في جدول المراجعة، وغيره يعيدها للبداية.
class NextAyahQuizScreen extends ConsumerStatefulWidget {
  const NextAyahQuizScreen({super.key, required this.surah, this.lessonId});

  final int surah;
  final String? lessonId;

  @override
  ConsumerState<NextAyahQuizScreen> createState() => _QuizState();
}

class _QuizState extends ConsumerState<NextAyahQuizScreen> {
  List<NextAyahQuestion>? _qs;
  int _i = 0;
  int _correct = 0;
  int? _picked;
  bool _saved = false;

  bool get _finished => _qs != null && _i >= _qs!.length;

  void _pick(int option) {
    if (_picked != null) return;
    final ok = option == _qs![_i].answer;
    Sfx.play(ok ? SfxSound.correct : SfxSound.wrong);
    setState(() {
      _picked = option;
      if (ok) _correct++;
    });
  }

  void _next() {
    setState(() {
      _i++;
      _picked = null;
    });
    if (_finished) _record();
  }

  Future<void> _record() async {
    if (_saved || widget.lessonId == null) return;
    _saved = true;
    final childId = ref.read(selectedChildIdProvider);
    if (childId == null) return;
    await ref.read(reviewRepositoryProvider).recordReview(
        childId, widget.lessonId!,
        remembered: nextAyahPassed(_correct, _qs!.length));
    ref.invalidate(dueReviewProvider);
    ref.read(syncServiceProvider)?.pushChildInBackground(childId);
  }

  @override
  Widget build(BuildContext context) {
    final surah = ref.watch(surahProvider(widget.surah));
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: Text(surah.valueOrNull?.name ?? 'أكمل الآية'),
      ),
      body: surah.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: IconButton.filled(
            key: const Key('quiz_retry'),
            iconSize: 40,
            onPressed: () => ref.invalidate(surahProvider(widget.surah)),
            icon: const Icon(Icons.refresh),
          ),
        ),
        data: (s) {
          _qs ??= buildNextAyahQuiz([for (final a in s.ayahs) a.text]);
          final qs = _qs!;
          if (qs.isEmpty) {
            return const Center(
                child: Text('السورة قصيرة جدًا على هذه اللعبة',
                    style: TextStyle(fontSize: 20, color: AppColors.navy)));
          }
          if (_finished) return _result(qs.length);
          return _question(qs[_i], qs.length);
        },
      ),
    );
  }

  Widget _question(NextAyahQuestion q, int total) => SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              key: ValueKey('quiz_page_$_i'),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                Text(
                    'السؤال ${displayDigits(_i + 1)} من ${displayDigits(total)}',
                    key: const Key('quiz_counter'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2F0),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text('${q.prompt} ﴿${displayDigits(q.promptNumber)}﴾',
                      key: const Key('quiz_prompt'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: 24,
                          height: 2.1,
                          color: AppColors.navy)),
                ),
                const SizedBox(height: 14),
                const Text('ما الآية التي تليها؟',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                for (final (j, o) in q.options.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Tactile(
                      tapKey: Key('quiz_option_$j'),
                      color: _optionColor(q, j),
                      gradient: false,
                      sound: false,
                      radius: 20,
                      depth: 4,
                      border: _teal.withValues(alpha: 0.35),
                      onTap: () => _pick(j),
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(o,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: 21,
                                height: 2,
                                color: AppColors.navy)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_picked != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(height: 6),
                Text(
                  _picked == q.answer
                      ? 'أحسنت! ✔'
                      : 'الآية الصحيحة باللون الأخضر، ستتذكرها في المرة القادمة',
                  key: const Key('quiz_feedback'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: _picked == q.answer
                          ? const Color(0xFF2E7D32)
                          : AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  key: const Key('quiz_next'),
                  style: FilledButton.styleFrom(
                      backgroundColor: _teal,
                      minimumSize: const Size.fromHeight(54)),
                  onPressed: _next,
                  child: const Text('التالي',
                      style:
                          TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
        ]),
      );

  Color _optionColor(NextAyahQuestion q, int j) {
    if (_picked == null) return Colors.white;
    if (j == q.answer) return const Color(0xFFC8E6C9);
    if (j == _picked) return const Color(0xFFFFCDD2);
    return Colors.white;
  }

  Widget _result(int total) {
    final passed = nextAyahPassed(_correct, total);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Mascot(
                size: 140, pose: passed ? MascotPose.cheer : MascotPose.think),
            const SizedBox(height: 14),
            Text('${displayDigits(_correct)} من ${displayDigits(total)}',
                key: const Key('quiz_score'),
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 34,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              passed
                  ? 'ما شاء الله! السورة ثابتة في ذاكرتك، نراجعها بعد مدة أطول'
                  : 'لا بأس، استمع للسورة مرة أخرى، وسنراجعها معًا غدًا',
              key: const Key('quiz_verdict'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 19,
                  height: 1.6,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('quiz_done'),
              style: FilledButton.styleFrom(
                  backgroundColor: _teal, minimumSize: const Size(200, 54)),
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
