import 'dart:math';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'meanings_view.dart';
import 'quran_credit.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/parent_gate.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/providers.dart';
import '../../data/quran/quran_player.dart';
import '../../data/quran/quran_source.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/lesson.dart';

/// خطوة سورة: النص من المصدر (يُخفى للبراعم) وتلاوة آية آية مع تمييز الآية
/// الحالية، والصفحة تتبع القارئ، وزر التلاوة يوقفها ويكملها من آيتها.
class SurahStepView extends ConsumerStatefulWidget {
  const SurahStepView({
    super.key,
    required this.step,
    required this.textFree,
    this.meanings = false,
    required this.icon,
    required this.onDone,
    this.next,
  });

  final LessonStep step;
  final bool textFree;

  /// إظهار «معاني الآيات» (للناشئة والمراهقين).
  final bool meanings;
  final String icon;
  final VoidCallback onDone;
  final Widget? next;

  @override
  ConsumerState<SurahStepView> createState() => _SurahStepViewState();
}

class _SurahStepViewState extends ConsumerState<SurahStepView> {
  bool _playing = false;

  /// الآية التي تُتلى، أو التي أوقف الطفل التلاوة عندها. -1 = البسملة،
  /// وnull = لا شيء.
  int? _current;

  /// يزيد مع كل تشغيل وإيقاف: ما أوقفه الطفل لا يُحسب تلاوة مكتملة.
  int _run = 0;
  late final QuranPlayer _player;

  /// نص الآيات على الشاشة، لمعرفة موضع الآية منه.
  final _ayahs = GlobalKey();

  @override
  void initState() {
    super.initState();
    _player = ref.read(quranPlayerProvider);
  }

  @override
  void dispose() {
    _player.stop();
    super.dispose();
  }

  Future<void> _play(Surah s) async {
    if (_playing) {
      // البراعم يلمسون الزر كثيرًا، فلا توقف لمستُهم التلاوة.
      if (widget.textFree) return;
      _run++;
      setState(() => _playing = false);
      await _player.stop();
      return;
    }
    final run = ++_run;
    final first = s.basmala == null ? 0 : -1;
    final from = (_current ?? first) - first;
    setState(() => _playing = true);
    final urls = [
      if (s.basmala != null) s.basmala!.audioUrl,
      for (final a in s.ayahs) a.audioUrl,
    ];
    await _player.playAll(
      urls.sublist(from),
      repeatEach: widget.step.repeatEach,
      onAyah: (i) {
        if (!mounted || run != _run) return;
        setState(() => _current = first + from + i);
        _follow(s);
      },
    );
    if (!mounted || run != _run) return;
    setState(() {
      _playing = false;
      _current = null;
    });
    widget.onDone();
  }

  static String _ayahText(Ayah a) =>
      '${a.text} ﴿${displayDigits(a.numberInSurah)}﴾ ';

  /// الصفحة تتبع القارئ: تبقى ساكنة ما دامت الآية ظاهرة كلها، وحين تقترب من
  /// آخر الشاشة تصعد إلى أعلاها.
  void _follow(Surah s) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = _ayahs.currentContext;
        final i = _current;
        if (!mounted || at == null || i == null) return;
        final page = Scrollable.maybeOf(at)?.position;
        final text = at.findRenderObject();
        final view = RenderAbstractViewport.maybeOf(text);
        if (page == null || view == null || text is! RenderParagraph) return;
        // لا نسحب الصفحة من تحت إصبع الطفل وهو يمرّرها.
        if (page.isScrollingNotifier.value) return;
        var to = 0.0;
        if (i >= 0) {
          final start =
              s.ayahs.take(i).fold(0, (n, a) => n + _ayahText(a).length);
          final lines = text.getBoxesForSelection(TextSelection(
              baseOffset: start, extentOffset: start + s.ayahs[i].text.length));
          if (lines.isEmpty) return;
          final ayah = lines
              .map((b) => b.toRect())
              .reduce((a, b) => a.expandToInclude(b));
          final top = view.getOffsetToReveal(text, 0, rect: ayah).offset;
          final height = page.viewportDimension;
          if (top >= page.pixels &&
              top + ayah.height <= page.pixels + height * 0.8) {
            return;
          }
          to = top - (ayah.height > height * 0.7 ? 12 : height * 0.15);
        }
        page.animateTo(min(max(to, page.minScrollExtent), page.maxScrollExtent),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut);
      });

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(surahProvider(widget.step.surah));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmojiOrText('📶', size: 64),
            if (!widget.textFree)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('تعذّر تحميل السورة، تأكد من الاتصال بالإنترنت',
                    textAlign: TextAlign.center),
              ),
            IconButton.filled(
              key: const Key('surah_retry'),
              iconSize: 40,
              onPressed: () => ref.invalidate(surahProvider(widget.step.surah)),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
      data: (s) => widget.textFree ? _toddler(s) : _withText(context, s),
    );
  }

  Widget _playButton(Surah s, {double size = 120}) => Material(
        color: _playing ? AppColors.gold : AppColors.terracotta,
        shape: const CircleBorder(),
        child: InkWell(
          key: const Key('surah_play'),
          customBorder: const CircleBorder(),
          onTap: () => _play(s),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
                !_playing
                    ? Icons.play_arrow_rounded
                    : widget.textFree
                        ? Icons.graphic_eq
                        : Icons.pause_rounded,
                semanticLabel: _playing && !widget.textFree
                    ? 'أوقف التلاوة'
                    : 'اسمع التلاوة',
                size: size * 0.6,
                color: Colors.white),
          ),
        ),
      );

  Widget _toddler(Surah s) => SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmojiOrText(widget.icon, size: 96),
              const SizedBox(height: 24),
              _playButton(s),
              const SizedBox(height: 32),
              SizedBox(height: 72, child: widget.next),
            ],
          ),
        ),
      );

  Widget _withText(BuildContext context, Surah s) {
    // خط Amiri Quran: رسم المصحف بعلامات الضبط كاملة (رخصة OFL).
    TextStyle ayahStyle(bool on) => TextStyle(
          fontFamily: 'AmiriQuran',
          fontSize: 28,
          height: 2.2,
          color: AppColors.navy,
          backgroundColor: on ? AppColors.gold.withValues(alpha: 0.35) : null,
        );
    return SafeArea(
        child: LayoutBuilder(
      builder: (context, area) => Column(
        children: [
          Expanded(
            child: MoreBelow(
                child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(s.name,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall),
                if (widget.step.repeatEach > 1)
                  Text(
                      'نردّد خلف الشيخ: كل آية ${displayDigits(widget.step.repeatEach)} مرات',
                      textAlign: TextAlign.center),
                const SizedBox(height: 12),
                if (s.basmala != null)
                  Text(s.basmala!.text,
                      key: const Key('basmala'),
                      textAlign: TextAlign.center,
                      style: ayahStyle(_current == -1)),
                KeyedSubtree(
                  key: _ayahs,
                  child: Text.rich(
                    key: const Key('ayahs'),
                    textAlign: TextAlign.center,
                    TextSpan(children: [
                      for (var i = 0; i < s.ayahs.length; i++)
                        TextSpan(
                          text: _ayahText(s.ayahs[i]),
                          style: ayahStyle(_current == i),
                        ),
                    ]),
                  ),
                ),
                if (widget.meanings) ...[
                  const SizedBox(height: 12),
                  MeaningsPanel(
                      surah: s.number,
                      highlight: (_current ?? -1) >= 0 ? _current! + 1 : null),
                ],
                const SizedBox(height: 16),
                const QuranCredit(),
              ],
            )),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // على الشاشة القصيرة المساحة للآيات.
                _playButton(s, size: area.maxHeight < 560 ? 80 : 104),
                if (widget.next != null) ...[
                  const SizedBox(width: 24),
                  SizedBox(height: 72, child: widget.next),
                ],
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

/// خطوة حديث: النص كما نُسخ من مصدره، والراوي والمرجع، ورابط المصدر للأهل فقط.
class HadithStepView extends ConsumerWidget {
  const HadithStepView({super.key, required this.step, required this.next});

  final LessonStep step;
  final Widget next;

  static const _matn =
      TextStyle(fontSize: 24, height: 1.9, color: AppColors.navy);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(hadithProvider(step.hadith!));
    final t = Theme.of(context).textTheme;
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('تعذّر تحميل الحديث')),
      data: (h) => SafeArea(
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, area) {
              final narrator = Text('عن ${h.narrator}',
                  textAlign: TextAlign.center, style: t.titleMedium);
              // الرسمة الكبيرة حين يظهر معها الحديث كله ومرجعه، وإلا فصغيرة
              // بجانب الراوي، والمساحة لكلام الحديث.
              final roomy = 24 +
                      83 +
                      12 +
                      24 +
                      12 +
                      textHeight(
                          context, h.matn, _matn, area.maxWidth - 48 - 44) +
                      44 +
                      12 +
                      20 <=
                  area.maxHeight;
              return MoreBelow(
                child: SingleChildScrollView(
                  padding: roomy
                      ? const EdgeInsets.all(24)
                      : const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (roomy) ...[
                        const EmojiOrText('📜', size: 64),
                        const SizedBox(height: 12),
                        narrator,
                      ] else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const EmojiOrText('📜', size: 28),
                            const SizedBox(width: 8),
                            Flexible(child: narrator),
                          ],
                        ),
                      SizedBox(height: roomy ? 12 : 8),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 20, vertical: roomy ? 20 : 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.gold, width: 2),
                        ),
                        child: Text(h.matn,
                            key: const Key('hadith_matn'),
                            textAlign: TextAlign.center,
                            style: _matn),
                      ),
                      const SizedBox(height: 12),
                      Text(
                          '${h.reference}${h.grade == null ? '' : ' — ${h.grade}'}',
                          key: const Key('hadith_ref'),
                          textAlign: TextAlign.center,
                          style: t.titleSmall),
                      TextButton.icon(
                        key: const Key('hadith_source'),
                        onPressed: () =>
                            openExternalForParent(context, ref, h.url),
                        icon: const Icon(Icons.lock_outline, size: 18),
                        label: const Text('المصدر (لولي الأمر)'),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          // «التالي» ثابت أسفل الشاشة: لا يضيع تحت نص طويل.
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Center(child: SizedBox(height: 72, child: next)),
          ),
        ]),
      ),
    );
  }
}
