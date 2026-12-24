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
/// التكرار، ويخفي الآيات ليختبر حفظه. من سمع آيات المقطع كلها حُسب له يوم تدريب.
class SurahPracticeScreen extends ConsumerStatefulWidget {
  const SurahPracticeScreen({super.key, required this.surah});

  final int surah;

  @override
  ConsumerState<SurahPracticeScreen> createState() => _SurahPracticeState();
}

class _SurahPracticeState extends ConsumerState<SurahPracticeScreen> {
  late final _parts = surahParts(kKnownAyahCounts[widget.surah] ?? 0);

  /// السورة الطويلة تبدأ بمقطعها الأول، والقصيرة كلها.
  late (int, int)? _range = _parts.isEmpty ? null : _parts.first;
  int _times = 3;
  bool _covered = false;
  bool _heard = false;

  void _failed() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
        content: Text('تعذّر تشغيل التلاوة، تأكد من الاتصال بالإنترنت')));

  Future<void> _ended() async {
    Sfx.play(SfxSound.star);
    setState(() => _heard = true);
    await logHifzPractice(
        ProviderScope.containerOf(context, listen: false), [widget.surah]);
  }

  @override
  Widget build(BuildContext context) {
    final kid = ref.watch(selectedChildProvider).valueOrNull;
    final name = ref.watch(surahProvider(widget.surah)).valueOrNull?.name;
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
          if (_parts.isNotEmpty)
            _Parts(
                parts: _parts,
                value: _range,
                onPick: (r) => setState(() => _range = r)),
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
            child: SurahStepView(
              step: LessonStep(StepType.surah,
                  surah: widget.surah, repeatEach: _times),
              textFree: false,
              meanings: kid != null && showsMeanings(kid.band()),
              icon: '📖',
              onDone: () {},
              practice: SurahPractice(
                  range: _range,
                  covered: _covered,
                  onHeard: _ended,
                  onFailed: _failed),
              next: _heard
                  ? PopIn(
                      child: Tactile(
                        tapKey: const Key('practice_done'),
                        color: AppColors.navy,
                        radius: 26,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 6),
                        onTap: () => context.pop(),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SurahLantern(glow: 1, width: 30),
                            SizedBox(width: 8),
                            Text('أحسنت!',
                                style: TextStyle(
                                    color: Color(0xFFFFE9BE),
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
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

/// مقاطع السورة الطويلة: خمس آيات في كل مقطع، أو السورة كلها.
class _Parts extends StatelessWidget {
  const _Parts(
      {required this.parts, required this.value, required this.onPick});

  final List<(int, int)> parts;
  final (int, int)? value;
  final ValueChanged<(int, int)?> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Row(
          children: [
            for (final (i, p) in [null, ...parts].indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  key: Key('practice_part_$i'),
                  selected: p == value,
                  showCheckmark: false,
                  selectedColor: _teal,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: _teal.withValues(alpha: 0.35)),
                  shape: const StadiumBorder(),
                  labelStyle: TextStyle(
                      fontFamily: 'Baloo',
                      color: p == value ? Colors.white : AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                  label: Text(p == null
                      ? 'كلها'
                      : 'الآيات ${displayDigits(p.$1)} إلى ${displayDigits(p.$2)}'),
                  onSelected: (_) => onPick(p),
                ),
              ),
          ],
        ),
      );
}
