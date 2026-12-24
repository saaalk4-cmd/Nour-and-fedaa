import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../data/quran/quran_source.dart' show kKnownAyahCounts;
import '../../domain/arabic_digits.dart';
import '../../domain/hifz_sky.dart';
import '../../domain/lesson.dart';
import '../lesson/meanings_view.dart';
import '../lesson/quran_hadith_steps.dart';
import 'lantern.dart';

const _teal = Color(0xFF12897B);

/// «اسمع وردّد»: سورة من «سماء حفظي» بصوت القارئ. يختار الطفل المقطع وعدد مرات
/// التكرار، ويخفي الآيات ليختبر حفظه. من سمع آيات المقطع كلها حُسب له يوم تدريب،
/// ويعود في السورة الطويلة إلى المقطع الذي كان فيه.
class SurahPracticeScreen extends ConsumerStatefulWidget {
  const SurahPracticeScreen({super.key, required this.surah});

  final int surah;

  @override
  ConsumerState<SurahPracticeScreen> createState() => _SurahPracticeState();
}

class _SurahPracticeState extends ConsumerState<SurahPracticeScreen> {
  late final _parts = surahParts(kKnownAyahCounts[widget.surah] ?? 0);

  /// المقطع المختار ([HifzLog.whole] = السورة كلها). null = لم يُعرف بعد أين كان
  /// الطفل في السورة الطويلة.
  late int? _part = _parts.isEmpty ? HifzLog.whole : null;

  /// المقاطع التي أتمّها، اليوم أو قبله.
  var _done = const <int>{};

  int _times = 3;
  bool _covered = false;
  bool _heard = false;

  /// أتمّ الآن آخر ما بقي من مقاطعها: يستحق «أحسنت!» لا مقطعًا آخر.
  bool _finished = false;

  /// يكمل من حيث كان في المرة السابقة، وأول مرة من المقطع الأول.
  void _resume() {
    final kid = ref.watch(selectedChildProvider);
    final sky = kid.valueOrNull == null
        ? null
        : ref.watch(hifzSkyProvider(kid.valueOrNull!.id));
    if (kid.isLoading || (sky?.isLoading ?? false)) return;
    final light = sky?.valueOrNull?.bySurah(widget.surah);
    _done = light?.done ?? const {};
    final last = light?.lastPart ?? 0;
    _part = last < _parts.length ? last : 0;
  }

  void _pick(int part) {
    setState(() {
      _part = part;
      _heard = _finished = false;
    });
    final childId = ref.read(selectedChildIdProvider);
    if (childId == null) return;
    unawaited(ref
        .read(hifzRepositoryProvider)
        .openPart(childId, widget.surah, part)
        .catchError((_) {/* يبدأ من موضعه القديم المرة القادمة */}));
  }

  /// المقطع التالي: أول ما بعد هذا مما لم يتمّه، ثم أول ما فاته قبله. ومن أتمّها
  /// كلها يراجعها بالترتيب. null = لا شيء بعد هذا المقطع.
  int? get _next {
    if (_part == HifzLog.whole || _finished) return null;
    final left = [
      for (var i = 0; i < _parts.length; i++)
        if (!_done.contains(i)) i
    ];
    return left.where((i) => i > _part!).firstOrNull ??
        left.firstOrNull ??
        (_part! + 1 < _parts.length ? _part! + 1 : null);
  }

  void _failed() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
        content: Text('تعذّر تشغيل التلاوة، تأكد من الاتصال بالإنترنت')));

  Future<void> _ended() async {
    Sfx.play(SfxSound.star);
    final now = _part == HifzLog.whole
        ? [for (var i = 0; i < _parts.length; i++) i]
        : [_part!];
    final all = {..._done, ...now};
    setState(() {
      _heard = true;
      _finished = _done.length < _parts.length && all.length == _parts.length;
      _done = all;
    });
    await logHifzPractice(
        ProviderScope.containerOf(context, listen: false), [widget.surah],
        parts: now);
  }

  @override
  Widget build(BuildContext context) {
    final kid = ref.watch(selectedChildProvider).valueOrNull;
    final name = ref.watch(surahProvider(widget.surah)).valueOrNull?.name;
    if (_part == null) _resume();
    final part = _part;
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: Text(name ?? 'اسمع وردّد'),
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _Times(
                    value: _times, onPick: (n) => setState(() => _times = n)),
                _CoverButton(
                    on: _covered,
                    onTap: () => setState(() => _covered = !_covered)),
              ],
            ),
          ),
          if (_parts.isNotEmpty && part != null)
            _Parts(parts: _parts, done: _done, value: part, onPick: _pick),
          if (_covered)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                  'اقرأ من حفظك. إن نسيت فالمس الآية تظهر أول كلمة منها.',
                  key: Key('practice_hint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ),
          Expanded(
            child: part == null
                ? const Center(child: CircularProgressIndicator())
                : SurahStepView(
                    step: LessonStep(StepType.surah,
                        surah: widget.surah, repeatEach: _times),
                    textFree: false,
                    meanings: kid != null && showsMeanings(kid.band()),
                    icon: '📖',
                    onDone: () {},
                    practice: SurahPractice(
                        range: part == HifzLog.whole ? null : _parts[part],
                        covered: _covered,
                        onHeard: _ended,
                        onFailed: _failed),
                    next: !_heard
                        ? null
                        : switch (_next) {
                            final n? => _Reward(
                                tapKey: const Key('practice_next'),
                                label: 'المقطع التالي',
                                onTap: () => _pick(n)),
                            null => _Reward(
                                tapKey: const Key('practice_done'),
                                label: 'أحسنت!',
                                onTap: () => context.pop()),
                          },
                  ),
          ),
        ],
      ),
    );
  }
}

/// فانوس منوّر بعد أن يتمّ الطفل ما اختاره: إلى المقطع التالي، أو «أحسنت!».
class _Reward extends StatelessWidget {
  const _Reward(
      {required this.tapKey, required this.label, required this.onTap});

  final Key tapKey;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PopIn(
        child: Tactile(
          tapKey: tapKey,
          color: AppColors.navy,
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          onTap: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SurahLantern(glow: 1, width: 30),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      style: const TextStyle(
                          color: Color(0xFFFFE9BE),
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );
}

/// مرات تكرار كل آية: مرة للاستماع، وثلاث أو خمس للترديد خلف القارئ.
class _Times extends StatelessWidget {
  const _Times({required this.value, required this.onPick});

  final int value;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsetsDirectional.only(start: 12, end: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: _teal.withValues(alpha: 0.35), width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.repeat_rounded, color: _teal, size: 24),
            const SizedBox(width: 4),
            for (final n in const [1, 3, 5])
              Semantics(
                button: true,
                selected: n == value,
                label: n == 1
                    ? 'كل آية مرة واحدة'
                    : 'كل آية ${displayDigits(n)} مرات',
                child: InkWell(
                  key: Key('practice_times_$n'),
                  customBorder: const CircleBorder(),
                  onTap: () => onPick(n),
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: n == value ? _teal : Colors.transparent,
                      ),
                      child: ExcludeSemantics(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('×${displayDigits(n)}',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                  color: n == value ? Colors.white : _teal,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _CoverButton extends StatelessWidget {
  const _CoverButton({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: on ? AppColors.navy : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
              color: AppColors.navy.withValues(alpha: on ? 1 : 0.3),
              width: 1.5),
        ),
        child: InkWell(
          key: const Key('practice_cover'),
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                    on
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: on ? Colors.white : AppColors.navy,
                    size: 24),
                const SizedBox(width: 6),
                Text(on ? 'أظهر الآيات' : 'أخفِ الآيات',
                    style: TextStyle(
                        color: on ? Colors.white : AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      );
}

/// مقاطع السورة الطويلة: خمس آيات في كل مقطع، أو السورة كلها. وعلى ما أتمّه
/// الطفل منها علامة ✓. يبقى المقطع المختار ظاهرًا وإن كان بعيدًا في الصف.
class _Parts extends StatefulWidget {
  const _Parts({
    required this.parts,
    required this.done,
    required this.value,
    required this.onPick,
  });

  final List<(int, int)> parts;
  final Set<int> done;

  /// ترتيب المقطع المختار، أو [HifzLog.whole].
  final int value;
  final ValueChanged<int> onPick;

  @override
  State<_Parts> createState() => _PartsState();
}

class _PartsState extends State<_Parts> {
  /// مفتاح لكل زر، وأولها زر السورة كلها.
  late final _chips = [
    for (var i = HifzLog.whole; i < widget.parts.length; i++) GlobalKey()
  ];

  GlobalKey _keyOf(int i) => _chips[i - HifzLog.whole];

  void _reveal({bool glide = true}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = _keyOf(widget.value).currentContext;
        if (chip == null) return;
        Scrollable.ensureVisible(chip,
            alignment: 0.5,
            duration:
                glide ? const Duration(milliseconds: 300) : Duration.zero);
      });

  @override
  void initState() {
    super.initState();
    _reveal(glide: false);
  }

  @override
  void didUpdateWidget(_Parts old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) _reveal();
  }

  Widget _chip(int i) {
    final on = i == widget.value;
    final done = widget.done.contains(i);
    final text = i == HifzLog.whole
        ? 'كلها'
        : 'الآيات ${displayDigits(widget.parts[i].$1)} '
            'إلى ${displayDigits(widget.parts[i].$2)}';
    return ChoiceChip(
      key: Key('practice_part_$i'),
      selected: on,
      showCheckmark: false,
      selectedColor: _teal,
      backgroundColor: Colors.white,
      side: BorderSide(color: _teal.withValues(alpha: 0.35)),
      shape: const StadiumBorder(),
      avatar: done
          ? Icon(Icons.check_circle_rounded,
              key: Key('practice_part_done_$i'),
              color: on ? Colors.white : hifzGreen,
              size: 20)
          : null,
      labelStyle: TextStyle(
          fontFamily: 'Baloo',
          color: on ? Colors.white : AppColors.navy,
          fontSize: 16,
          fontWeight: FontWeight.w800),
      label: Text(text, semanticsLabel: done ? '$text، أتممته' : null),
      onSelected: (_) => widget.onPick(i),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Row(
          children: [
            for (var i = HifzLog.whole; i < widget.parts.length; i++)
              Padding(
                key: _keyOf(i),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _chip(i),
              ),
          ],
        ),
      );
}
