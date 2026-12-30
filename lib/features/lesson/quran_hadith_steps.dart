import 'dart:async';
import 'dart:math';

import '../../core/widgets/emoji3d.dart';
import 'ayah_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/sound_ring.dart';
import 'meanings_view.dart';
import 'quran_credit.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/parent_gate.dart';
import '../../core/widgets/surah_missing.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/providers.dart';
import '../../data/quran/quran_player.dart';
import '../../data/quran/quran_source.dart';
import '../../domain/arabic_count.dart';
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
    this.from = 0,
    this.onAyah,
    required this.onDone,
    this.next,
    this.practice,
  });

  final LessonStep step;
  final bool textFree;

  /// إظهار «معاني الآيات» (للناشئة والمراهقين).
  final bool meanings;
  final String icon;

  /// الآية التي خرج الطفل عندها: يكمل القارئ منها.
  final int from;

  /// أين القارئ الآن. وحين تنتهي التلاوة يعود إلى 0: أول السورة.
  final ValueChanged<int>? onAyah;
  final VoidCallback onDone;
  final Widget? next;

  /// أدوات الحفظ في شاشة «اسمع وردّد» (null في الدروس).
  final SurahPractice? practice;

  @override
  ConsumerState<SurahStepView> createState() => _SurahStepViewState();
}

/// ما يزيد على خطوة السورة في شاشة «اسمع وردّد»: مقطع من السورة، وتغطية
/// الآيات ليختبر الطفل حفظه. لمس الآية يكشفها إن غُطّيت، وإلا بدأ القارئ منها.
class SurahPractice {
  const SurahPractice({
    this.range,
    this.covered = false,
    required this.onHeard,
  });

  /// رقما أول آية وآخر آية في المقطع (null = السورة كلها).
  final (int, int)? range;
  final bool covered;

  /// انتهت التلاوة وقد سمع الطفل كل آيات المقطع، متصلة أو على مرات.
  final VoidCallback onHeard;
}

class _SurahStepViewState extends ConsumerState<SurahStepView> {
  bool _playing = false;

  /// سُمع صوت أول آية من هذا التشغيل.
  bool _sounding = false;

  /// الآية التي تُتلى، أو التي توقفت التلاوة عندها. -1 = البسملة، وnull = لا
  /// شيء.
  late int? _current = widget.from > 0 ? widget.from : null;

  /// يزيد مع كل تشغيل وإيقاف: ما أوقفه الطفل لا يُحسب تلاوة مكتملة.
  int _run = 0;
  late final QuranPlayer _player;

  /// نص الآيات على الشاشة، لمعرفة موضع الآية منه.
  final _ayahs = GlobalKey();

  /// ما كشفه الطفل من الآيات المغطّاة.
  final _peeks = <int, AyahPeek>{};

  /// ما سمعه من آيات المقطع: من يبدأ من آخر آية لم يسمع المقطع بعد.
  final _heard = <int>{};

  @override
  void initState() {
    super.initState();
    _player = ref.read(quranPlayerProvider);
    ref.listenManual(surahProvider(widget.step.surah), (_, s) {
      if (s.valueOrNull case final loaded?) {
        // درس تغيّر بعد أن خرج منه الطفل: من أول السورة.
        if ((_current ?? 0) >= _shown(loaded).length) _current = null;
        _getReady(loaded);
      }
    }, fireImmediately: true);
  }

  /// التنزيل المسبق الجاري: يتوقف إن غادر الطفل الشاشة أو غيّر المقطع.
  int _ahead = 0;

  /// تُنزَّل التلاوة والطفل ينظر إلى السورة، فتبدأ مع أول لمسة.
  void _getReady(Surah s) {
    final mine = ++_ahead;
    ref
        .read(ayahAudioCacheProvider)
        .prefetch(_urls(s), keepGoing: () => mounted && mine == _ahead)
        .ignore();
  }

  /// ما يُتلى: البسملة إن كان المعروض من أول السورة، ثم آياته.
  List<String> _urls(Surah s) => [
        if (_basmala(s) case final b?) b.audioUrl,
        for (final a in _shown(s)) a.audioUrl,
      ];

  @override
  void didUpdateWidget(SurahStepView old) {
    super.didUpdateWidget(old);
    final now = widget.practice, before = old.practice;
    if (now?.range != before?.range) {
      final s = ref.read(surahProvider(widget.step.surah)).valueOrNull;
      if (s != null) _getReady(s);
      _run++;
      if (_playing) _player.stop();
      _playing = false;
      _current = null;
      _peeks.clear();
      _heard.clear();
    }
    if (now?.covered != before?.covered) _peeks.clear();
    // عدد جديد للتكرار أثناء التلاوة: يكمل القارئ من آيته بالعدد الجديد.
    if (_playing && widget.step.repeatEach != old.step.repeatEach) {
      final s = ref.read(surahProvider(widget.step.surah)).valueOrNull;
      if (s != null) _playFrom(s, _current);
    }
  }

  @override
  void dispose() {
    _player.stop();
    super.dispose();
  }

  List<Ayah> _shown(Surah s) => switch (widget.practice?.range) {
        (final a, final b) => s.ayahs.sublist(a - 1, b),
        null => s.ayahs,
      };

  /// البسملة قبل أول السورة، لا قبل مقطع من وسطها.
  Ayah? _basmala(Surah s) =>
      (widget.practice?.range?.$1 ?? 1) == 1 ? s.basmala : null;

  Future<void> _playFrom(Surah s, int? i) async {
    _run++;
    _playing = false;
    _current = i;
    await _play(s);
  }

  void _tapped(Surah s, int i) {
    if (!widget.practice!.covered) {
      _playFrom(s, i);
      return;
    }
    setState(() =>
        _peeks[i] = (_peeks[i] ?? AyahPeek.covered).next(_shown(s)[i].text));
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
    final basmala = _basmala(s);
    final first = basmala == null ? 0 : -1;
    final from = (_current ?? first) - first;
    var reached = -1;
    setState(() {
      _playing = true;
      _sounding = false;
    });
    final urls = _urls(s);
    await _player.playAll(
      urls.sublist(from),
      repeatEach: widget.step.repeatEach,
      onAyah: (i) {
        if (!mounted || run != _run) return;
        reached = from + i;
        _heard.add(first + from + i);
        setState(() {
          _sounding = true;
          _current = first + from + i;
        });
        widget.onAyah?.call(max(_current!, 0));
        _follow(s);
      },
    );
    if (!mounted || run != _run) return;
    final whole = reached == urls.length - 1;
    setState(() {
      _playing = false;
      // ما انقطع في وسطه يكمل من آيته.
      if (whole) _current = null;
    });
    if (whole) {
      widget.onAyah?.call(0);
      if (_heard.where((i) => i >= 0).length == _shown(s).length) {
        widget.practice?.onHeard();
      }
    }
    widget.onDone();
  }

  /// الصفحة تتبع القارئ: تبقى ساكنة ما دامت الآية ظاهرة كلها، وحين تقترب من
  /// آخر الشاشة تصعد إلى أعلاها.
  void _follow(Surah s) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = _ayahs.currentContext;
        final i = _current;
        if (!mounted || at == null || i == null) return;
        final page = Scrollable.maybeOf(at)?.position;
        final text = at.findRenderObject();
        final view = RenderAbstractViewport.maybeOf(text);
        if (page == null || view == null || text == null) return;
        // لا نسحب الصفحة من تحت إصبع الطفل وهو يمرّرها.
        if (page.isScrollingNotifier.value) return;
        var to = 0.0;
        if (i >= 0) {
          final lines = AyahText.lineRects(_ayahs, _shown(s), i);
          if (lines.isEmpty) return;
          final ayah = lines.reduce((a, b) => a.expandToInclude(b));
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

  /// فُتحت السورة، فتصعد إلى الآية التي خرج الطفل عندها.
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(surahProvider(widget.step.surah));
    // معانيها تظهر معها، لا بعدها.
    final meanings =
        widget.meanings ? ref.watch(meaningsProvider(widget.step.surah)) : null;
    const waiting = Center(child: CircularProgressIndicator());
    return async.when(
      loading: () => waiting,
      error: (_, __) =>
          SurahMissing(widget.step.surah, textFree: widget.textFree),
      data: (s) {
        if (meanings?.isLoading ?? false) return waiting;
        if (!_opened && _current != null) _follow(s);
        _opened = true;
        return widget.textFree ? _toddler(s) : _withText(context, s);
      },
    );
  }

  Widget _playButton(Surah s, {double size = 120}) => SoundRing(
        waiting: _playing && !_sounding,
        child: Material(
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
    final practice = widget.practice;
    final ayahs = _shown(s);
    final basmala = _basmala(s);
    return SafeArea(
        child: LayoutBuilder(
      builder: (context, area) => Column(
        children: [
          Expanded(
            child: MoreBelow(
                child: ListView(
              // صفحة لكل مقطع: يُقرأ الجديد من أوله، لا من موضع الذي قبله.
              key: ValueKey(practice?.range),
              padding: const EdgeInsets.all(20),
              children: [
                // في «اسمع وردّد» الاسم أعلى الشاشة، والمساحة للآيات.
                if (practice == null)
                  Text(s.name,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                if (widget.step.repeatEach > 1 && practice == null)
                  Text(
                      'نردّد خلف الشيخ: كل آية ${timesCount(widget.step.repeatEach)}',
                      textAlign: TextAlign.center),
                if (practice == null) const SizedBox(height: 12),
                if (basmala != null)
                  Text(basmala.text,
                      key: const Key('basmala'),
                      textAlign: TextAlign.center,
                      style: AyahText.style(on: _current == -1)),
                AyahText(
                  ayahs: ayahs,
                  paragraph: _ayahs,
                  textKey: const Key('ayahs'),
                  current: _current,
                  peek: practice?.covered ?? false
                      ? (i) => _peeks[i] ?? AyahPeek.covered
                      : null,
                  onTap: practice == null ? null : (i) => _tapped(s, i),
                ),
                if (widget.meanings) ...[
                  const SizedBox(height: 12),
                  MeaningsPanel(
                      surah: s.number,
                      highlight: (_current ?? -1) >= 0
                          ? ayahs[_current!].numberInSurah
                          : null),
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
                  Flexible(child: SizedBox(height: 72, child: widget.next)),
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
      error: (_, __) => const NotRead(),
      data: (h) => SafeArea(
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, area) {
              final narrator = Text(h.fromNarrator,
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
