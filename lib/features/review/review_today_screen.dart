import 'dart:async';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/providers.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/lesson.dart';
import '../../domain/next_ayah_quiz.dart';

const _teal = Color(0xFF2E8B83);

/// سطر بطاقة المراجعة: كم درسًا ينتظر الطفل.
String reviewWaiting(int n) => switch (n) {
      1 => 'درس واحد ينتظرك حتى لا تنساه',
      2 => 'درسان ينتظرانك حتى لا تنساهما',
      _ => '${lessonCount(n)} تنتظرك حتى لا تنساها',
    };

/// درس مستحق للمراجعة اليوم، مع رقم سورته إن كان درس حفظ.
typedef DueItem = ({Lesson lesson, int? surah});

int? surahOf(Lesson l) {
  for (final s in l.steps) {
    if (s.type == StepType.surah && s.surah > 0) return s.surah;
  }
  return null;
}

/// قائمة «مراجعة اليوم» للطفل المختار: دروس قليلة كل يوم حسب التكرار المتباعد.
final reviewTodayProvider = screenData<List<DueItem>>((ref) async {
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
                    reviewWaiting(due.length),
                    key: const Key('review_today_count'),
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white, size: 30),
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
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('تعذّر التحميل')),
        data: (list) => list.isEmpty
            ? const _AllDone()
            : ListView(
                padding: const EdgeInsets.all(18).clearOfSystemBar(context),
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
                            ? context.push('/review/quiz/${d.surah}?due=1')
                            : context.push('/lesson/${d.lesson.id}?review=1'),
                        child: Row(
                          children: [
                            EmojiOrText(
                                d.lesson.icon ?? (d.surah != null ? '📖' : '⭐'),
                                size: 32),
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
                            const Icon(Icons.chevron_right,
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
            Text('لا شيء باقٍ للمراجعة اليوم، أحسنت!',
                textAlign: TextAlign.center,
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
  const NextAyahQuizScreen({super.key, required this.surah, this.due = false});

  final int surah;

  /// من «مراجعة اليوم»: للسورة موعد تالٍ يعرفه الطفل من نتيجته.
  final bool due;

  @override
  ConsumerState<NextAyahQuizScreen> createState() => _QuizState();
}

class _QuizState extends ConsumerState<NextAyahQuizScreen> {
  List<NextAyahQuestion>? _qs;
  int _i = 0;
  int _correct = 0;
  int? _picked;
  bool _saved = false;

  /// نتيجة كل سؤال أجاب عنه الطفل، لشريط التقدم.
  final _results = <bool>[];

  bool get _finished => _qs != null && _i >= _qs!.length;

  void _pick(int option) {
    if (_picked != null) return;
    final ok = option == _qs![_i].answer;
    Sfx.play(ok ? SfxSound.correct : SfxSound.wrong);
    setState(() {
      _picked = option;
      _results.add(ok);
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
    if (_saved) return;
    _saved = true;
    final childId = ref.read(selectedChildIdProvider);
    if (childId == null) return;
    final passed = nextAyahPassed(_correct, _qs!.length);
    // تُحفظ النتيجة ولو أغلق الطفل الشاشة في الحال.
    final phone = ProviderScope.containerOf(context, listen: false);
    if (passed) unawaited(logHifzPractice(phone, [widget.surah]));
    final surahs = await phone.read(hifzRepositoryProvider).index();
    await phone.read(reviewRepositoryProvider).recordDue(
        childId, surahs.lessons.keys.where((l) => surahs.of(l) == widget.surah),
        remembered: passed);
    phone.invalidate(dueReviewProvider);
    phone.read(syncServiceProvider)?.pushChildInBackground(childId);
  }

  @override
  Widget build(BuildContext context) {
    final surah = ref.watch(surahProvider(widget.surah));
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const DecoratedBox(
            decoration: BoxDecoration(gradient: _band),
            child: SizedBox.expand()),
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
          // قياس السطر يحتاج خط الصفحة نفسها، وهذا ما تحت الـScaffold.
          return Builder(
              builder: (context) => _question(context, qs[_i], qs.length));
        },
      ),
    );
  }

  static const _promptStyle = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: 25,
      height: 2.1,
      color: AppColors.navy);
  static const _optionStyle = TextStyle(
      fontFamily: 'AmiriQuran', fontSize: 21, height: 2, color: AppColors.navy);

  Widget _question(BuildContext context, NextAyahQuestion q, int total) {
    final right = _picked == q.answer;
    return SafeArea(
      top: false,
      child: Column(children: [
        _ProgressBand(index: _i, total: total, results: _results),
        Expanded(
          child: ListView(
            key: ValueKey('quiz_page_$_i'),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              _AyahFrame(
                room: roomForMarks(context, [q.prompt], _promptStyle, 8),
                child: Text('${q.prompt} ﴿${displayDigits(q.promptNumber)}﴾',
                    key: const Key('quiz_prompt'),
                    textAlign: TextAlign.center,
                    style: _promptStyle),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Mascot(
                      size: 58,
                      pose: _picked == null
                          ? MascotPose.think
                          : right
                              ? MascotPose.cheer
                              : MascotPose.explain),
                  const SizedBox(width: 8),
                  const Expanded(child: _Bubble('ما الآية التي تليها؟')),
                ],
              ),
              const SizedBox(height: 14),
              for (final (j, o) in q.options.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 250),
                    // بعد الإجابة تبهت الآيات الأخرى، فتبقى العين على الصحيحة.
                    opacity: _picked != null && j != q.answer && j != _picked
                        ? 0.5
                        : 1,
                    child: Tactile(
                      tapKey: Key('quiz_option_$j'),
                      color: _optionColor(q, j),
                      gradient: false,
                      sound: false,
                      radius: 22,
                      depth: 5,
                      padding:
                          roomForMarks(context, q.options, _optionStyle, 6) +
                              const EdgeInsets.symmetric(horizontal: 12),
                      border: _optionBorder(q, j),
                      onTap: () => _pick(j),
                      child: Row(
                        children: [
                          _Mark(
                              state: _picked == null
                                  ? null
                                  : j == q.answer
                                      ? true
                                      : j == _picked
                                          ? false
                                          : null),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(o,
                                textAlign: TextAlign.center,
                                style: _optionStyle),
                          ),
                          // مساحة مقابلة للعلامة، فيبقى النص في المنتصف.
                          const SizedBox(width: 34),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_picked != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: right ? const Color(0xFFE3F6DC) : const Color(0xFFE8F1FB),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                  color: right ? AppColors.leaf : const Color(0xFF9CC3EA),
                  width: 2),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                right
                    ? 'أحسنت!'
                    : 'الآية الصحيحة باللون الأخضر، ستتذكرها في المرة القادمة',
                key: const Key('quiz_feedback'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: right ? const Color(0xFF2E7D32) : AppColors.navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Tactile(
                tapKey: const Key('quiz_next'),
                color: _teal,
                radius: 30,
                depth: 6,
                padding: const EdgeInsets.symmetric(vertical: 12),
                onTap: _next,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(_i + 1 >= total ? 'النتيجة' : 'التالي',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded,
                        color: Colors.white, size: 24),
                  ],
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  Color _optionColor(NextAyahQuestion q, int j) {
    if (_picked == null) return Colors.white;
    if (j == q.answer) return const Color(0xFFDDF3D5);
    if (j == _picked) return const Color(0xFFFFE0E5);
    return Colors.white;
  }

  Color _optionBorder(NextAyahQuestion q, int j) {
    if (_picked != null && j == q.answer) return AppColors.leaf;
    if (_picked != null && j == _picked) return const Color(0xFFE57C8E);
    return _teal.withValues(alpha: 0.3);
  }

  Widget _result(int total) {
    final passed = nextAyahPassed(_correct, total);
    final ratio = total == 0 ? 0.0 : _correct / total;
    final stars = ratio >= 1
        ? 3
        : ratio >= 0.6
            ? 2
            : ratio > 0
                ? 1
                : 0;
    return ConfettiBurst(
      play: passed,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Mascot(
                  size: 140,
                  pose: passed ? MascotPose.cheer : MascotPose.think),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 1; s <= 3; s++)
                    s <= stars
                        ? PopIn(
                            delayMs: 150 * s,
                            child: const Icon3D('star', size: 44))
                        : Icon(Icons.star_rounded,
                            size: 44,
                            color: AppColors.navy.withValues(alpha: 0.15)),
                ],
              ),
              const SizedBox(height: 6),
              Text('${displayDigits(_correct)} من ${displayDigits(total)}',
                  key: const Key('quiz_score'),
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 34,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(
                // من «سماء حفظي» بلا موعد مراجعة: تدريب لا يغيّر المواعيد.
                switch ((passed, widget.due)) {
                  (true, true) =>
                    'ما شاء الله! السورة ثابتة في ذاكرتك، نراجعها بعد مدة أطول',
                  (false, true) =>
                    'لا بأس، استمع للسورة مرة أخرى، وسنراجعها معًا غدًا',
                  (true, false) =>
                    'ما شاء الله! كل تدريب يثبّت السورة في ذاكرتك',
                  (false, false) =>
                    'لا بأس، استمع للسورة مرة أخرى ثم أعد اللعبة',
                },
                key: const Key('quiz_verdict'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 19,
                    height: 1.6,
                    fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 220,
                child: Tactile(
                  tapKey: const Key('quiz_done'),
                  color: _teal,
                  radius: 30,
                  depth: 6,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  onTap: () => context.pop(),
                  child: const Center(
                    child: Text('تم',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ورق المصحف الهادئ خلف المسابقة، وشريط القسم الأخضر المائل للزرقة.
const _paper = Color(0xFFFBF6EA);
const _band = LinearGradient(
  begin: Alignment.centerRight,
  end: Alignment.centerLeft,
  colors: [Color(0xFF237A73), Color(0xFF3AA39A)],
);

/// شريط أعلى المسابقة: رقم السؤال، وقطعة لكل سؤال تتلون بنتيجته.
class _ProgressBand extends StatelessWidget {
  const _ProgressBand(
      {required this.index, required this.total, required this.results});

  final int index;
  final int total;
  final List<bool> results;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
        decoration: const BoxDecoration(
          gradient: _band,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        child: Column(
          children: [
            Text(
                'السؤال ${displayDigits(index + 1)} من ${displayDigits(total)}',
                key: const Key('quiz_counter'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var k = 0; k < total; k++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: k < results.length
                            ? (results[k]
                                ? const Color(0xFFA6E58A)
                                : const Color(0xFFFFB3C0))
                            : k == index
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
}

/// إطار مزدوج بلون ذهبي كحاشية المصحف حول الآية.
class _AyahFrame extends StatelessWidget {
  const _AyahFrame({required this.room, required this.child});

  /// ما فوق الآية وتحتها داخل الإطار.
  final EdgeInsets room;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDF6),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.gold, width: 2.5),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Container(
          padding: room + const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.45), width: 1),
          ),
          child: child,
        ),
      );
}

/// فقاعة كلام الفانوس.
class _Bubble extends StatelessWidget {
  const _Bubble(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _teal.withValues(alpha: 0.25), width: 1.5),
        ),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.navy,
                fontSize: 19,
                fontWeight: FontWeight.w800)),
      );
}

/// دائرة بجانب الخيار: فارغة قبل الإجابة، ✓ للصحيحة، ✗ لاختيار خطأ.
/// أيقونة لا نص، فيبقى نص الآية وحده داخل الخيار.
class _Mark extends StatelessWidget {
  const _Mark({required this.state});

  final bool? state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (s == null) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _teal.withValues(alpha: 0.35), width: 2),
        ),
      );
    }
    return PopIn(
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: s ? AppColors.leaf : const Color(0xFFE57C8E),
        ),
        child: Icon(s ? Icons.check_rounded : Icons.close_rounded,
            color: Colors.white, size: 20),
      ),
    );
  }
}
