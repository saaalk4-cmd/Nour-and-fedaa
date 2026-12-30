import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/sound_ring.dart';
import '../../core/widgets/stars_won.dart';
import '../../core/feedback/sfx.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/page_turner.dart';
import '../../core/widgets/surah_missing.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../data/recitation/recitation_store.dart';
import '../../data/recitation/voice.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/lesson.dart';
import '../../data/quran/quran_player.dart';
import '../../data/quran/quran_source.dart' show Ayah, Surah, kKnownAyahCounts;
import '../../domain/hifz_sky.dart' show surahParts;
import '../lesson/ayah_text.dart';
import '../lesson/meanings_view.dart';

const _green = Color(0xFF2F6B55);

/// السور التي في منهج الطفل (من دروس قسم القرآن لفئته)، بلا تكرار وبترتيب المنهج.
final reciteSurahsProvider =
    screenDataFor<List<({int surah, String title})>, AgeBand>(
        (ref, band) async {
  final lessons = await ref.watch(
      sectionLessonsProvider((section: SectionIds.quran, band: band)).future);
  final seen = <int>{};
  return [
    for (final l in lessons)
      for (final s in l.steps)
        if (s.type == StepType.surah && s.surah > 0 && seen.add(s.surah))
          (surah: s.surah, title: l.title),
  ];
});

/// ما سجّله الطفل من كل سورة.
final _recordedProvider = screenDataFor<Map<int, Set<int>>, int>(
    (ref, childId) => ref.watch(recitationStoreProvider).recorded(childId));

/// «سمّعني»: يختار الطفل سورة من منهجه ليسمّعها.
class ReciteSurahsScreen extends ConsumerWidget {
  const ReciteSurahsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final band = child?.band() ?? AgeBand.atfal;
    final surahs = ref.watch(reciteSurahsProvider(band));
    final recorded = child == null
        ? const <int, Set<int>>{}
        : ref.watch(_recordedProvider(child.id)).valueOrNull ?? const {};
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        title: const Text('سمّعني'),
      ),
      body: surahs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32)
              .clearOfSystemBar(context),
          children: [
            const Row(
              children: [
                Mascot(size: 90, pose: MascotPose.explain),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'اسمع القارئ، ثم سجّل تلاوتك واسمع نفسك.\n'
                    'تسجيلك يبقى على هذا الجهاز فقط.',
                    style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        height: 1.6,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 30),
                child: Text('لا توجد سور في منهجك بعد',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.navy, fontSize: 18)),
              ),
            for (final s in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Tactile(
                  tapKey: Key('recite_surah_${s.surah}'),
                  color: Colors.white,
                  border: const Color(0xFFD5E6DD),
                  gradient: false,
                  onTap: () async {
                    await context.push('/recite/${s.surah}');
                    if (context.mounted) ref.invalidate(_recordedProvider);
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.mic_rounded, color: _green, size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(s.title,
                            style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                      ),
                      if (recorded[s.surah] case final ayahs?)
                        EmojiText('🎙️ ${displayDigits(ayahs.length)}',
                            style: const TextStyle(
                                color: _green,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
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

/// تسميع سورة آية آية: القارئ ← تسجيل ← استماع للنفس ← تقييم.
class ReciteScreen extends ConsumerWidget {
  const ReciteScreen({super.key, required this.surah});

  final int surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(surahProvider(surah));
    final kid = ref.watch(selectedChildProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF4FAF6),
      appBar: AppBar(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        title: Text(s.valueOrNull?.name ?? 'سمّعني'),
      ),
      body: s.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => SurahMissing(surah),
        data: (s) => kid.isLoading && !kid.hasValue
            ? const Center(child: CircularProgressIndicator())
            : _SurahRecite(surah: s, child: kid.valueOrNull),
      ),
    );
  }
}

enum _Mode { idle, reciter, recording, playback, all }

/// لماذا لم يبدأ التسجيل، أو لم يُحفظ.
enum _MicTrouble {
  denied('نحتاج إذن الميكروفون لتسجيل تلاوتك. اسمح به من إعدادات الهاتف.'),
  busy('تعذّر تشغيل الميكروفون. أغلق أي تطبيق يستعمله ثم حاول مرة أخرى.'),
  silent('لم يصل صوتك. اضغط «سجّل» واقرأ الآية، ثم اضغط «إيقاف».'),
  full('لا مكان للتسجيل على الهاتف. يُفرغ ولي الأمر قليلًا من ذاكرته، ثم '
      'حاول مرة أخرى.');

  const _MicTrouble(this.message);
  final String message;
}

/// صفحة لكل آية، وصوت واحد للسورة كلها: صوت الآية التي على الشاشة.
class _SurahRecite extends ConsumerStatefulWidget {
  const _SurahRecite({required this.surah, required this.child});

  final Surah surah;
  final Child? child;

  @override
  ConsumerState<_SurahRecite> createState() => _SurahReciteState();
}

class _SurahReciteState extends ConsumerState<_SurahRecite> {
  /// تُفتح الصفحات بعد معرفة ما سجّله الطفل.
  PageController? _pages;
  int _page = 0;

  /// الآيات المسجّلة، وتقييم الطفل لتسجيله.
  final _done = <int>{};
  final _stars = <int, int>{};

  _Mode _mode = _Mode.idle;
  _MicTrouble? _trouble;
  Timer? _limit;

  /// الميكروفون يفتح (لحظة، أو حتى يجيب الأهل عن الإذن) أو يُغلق.
  bool _micBusy = false;

  /// رقم الصوت الجاري: ما أُوقف لا يغيّر الأزرار حين ينتهي.
  int _run = 0;

  /// سُمع صوت القارئ (قبله قد يكون الإنترنت بطيئًا).
  bool _sounding = false;

  /// تُخفى الآيات ليقرأها الطفل من حفظه، وتظهر كل آية بعد تسجيلها.
  bool _covered = false;
  final _peek = <int, AyahPeek>{};

  late final VoiceRecorder _rec = ref.read(voiceRecorderProvider);
  late final QuranPlayer _quran = ref.read(quranPlayerProvider);
  late final ClipPlayer _own = ref.read(clipPlayerProvider);
  late final RecitationStore _store = ref.read(recitationStoreProvider);

  /// حد أقصى للتسجيل الواحد: يكفي أطول آية ولا يملأ المساحة إن نُسي.
  static const maxSeconds = 90;

  int get _childId => widget.child?.id ?? 0;
  int get _surah => widget.surah.number;
  List<Ayah> get _ayahs => widget.surah.ayahs;
  int get _ayah => _ayahs[_page].numberInSurah;

  bool get _free => _mode == _Mode.idle && !_micBusy;

  /// لا تتحرك الصفحة والطفل يسجّل، ولا وهو يسمع السورة كلها: تمشي وحدها.
  bool get _still => _micBusy || _mode == _Mode.recording || _mode == _Mode.all;
  bool get _whole => _ayahs.every((a) => _done.contains(a.numberInSurah));

  @override
  void initState() {
    super.initState();
    _rec;
    _quran;
    _own;
    _load();
  }

  Future<void> _load() async {
    try {
      _done.addAll((await _store.recorded(_childId))[_surah] ?? const {});
      _stars.addAll(await _store.stars(_childId, _surah));
    } catch (e) {
      debugPrint('recordings not read: $e'); // مساحة ممتلئة مثلًا
    }
    if (!mounted) return;
    setState(() {
      // أول آية بقيت بلا تسجيل، والسورة المكتملة من أولها.
      _page =
          max(0, _ayahs.indexWhere((a) => !_done.contains(a.numberInSurah)));
      _pages = PageController(initialPage: _page);
    });
  }

  @override
  void dispose() {
    _limit?.cancel();
    if (_mode == _Mode.recording) unawaited(_rec.stop());
    _hush();
    _pages?.dispose();
    super.dispose();
  }

  /// يسكت ما يُسمَع الآن.
  void _hush() {
    _run++;
    if (_mode == _Mode.reciter) unawaited(_quran.stop());
    if (_mode == _Mode.playback || _mode == _Mode.all) unawaited(_own.stop());
  }

  void _finish(int run) {
    if (mounted && run == _run) setState(() => _mode = _Mode.idle);
  }

  void _turned(int i) {
    if (_mode != _Mode.all) {
      _hush();
      _mode = _Mode.idle;
    }
    setState(() {
      _page = i;
      _trouble = null;
      _peek.remove(i);
    });
  }

  Future<void> _go(int i) async {
    if ((i - _page).abs() > 1) return _pages!.jumpToPage(i);
    await _pages!.animateToPage(i,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  /// يتلو القارئ الآية، ولمسة ثانية توقفه.
  Future<void> _reciter() async {
    if (_mode == _Mode.reciter) return _quran.stop();
    if (!_free) return;
    final run = ++_run;
    setState(() {
      _mode = _Mode.reciter;
      _sounding = false;
    });
    await _quran.playAll([_ayahs[_page].audioUrl], onAyah: (_) {
      if (mounted && run == _run) setState(() => _sounding = true);
    });
    _finish(run);
  }

  Future<void> _record() async {
    if (_mode == _Mode.recording) return _endRecording();
    if (!_free) return;
    setState(() => _micBusy = true);
    final trouble = await _openMic();
    // خرج الطفل والميكروفون يفتح: لا يبقى مفتوحًا بعده.
    if (!mounted) return trouble == null ? _rec.stop() : null;
    setState(() {
      _micBusy = false;
      _trouble = trouble;
      if (trouble != null) return;
      _mode = _Mode.recording;
      _peek.remove(_page);
    });
    if (trouble != null) return;
    _limit = Timer(const Duration(seconds: maxSeconds), () {
      if (mounted && _mode == _Mode.recording) _endRecording();
    });
  }

  Future<void> _endRecording() async {
    if (_micBusy) return;
    _micBusy = true;
    _limit?.cancel();
    final ayah = _ayah, before = _whole;
    final trouble = await _closeMic(ayah);
    if (!mounted) return;
    setState(() {
      _micBusy = false;
      _mode = _Mode.idle;
      _trouble = trouble;
      // قرأها من حفظه: تظهر الآن ليسمع نفسه وعينه عليها.
      _peek[_page] = AyahPeek.open;
      if (trouble != null) return;
      _done.add(ayah);
      _stars.remove(ayah);
    });
    if (trouble != null) return;
    Sfx.play(_whole && !before ? SfxSound.cheer : SfxSound.correct);
    await logHifzPractice(
        ProviderScope.containerOf(context, listen: false), [_surah],
        parts: _finishedPart(ayah));
  }

  /// يبدأ التسجيل، أو يقول لماذا لم يبدأ.
  Future<_MicTrouble?> _openMic() async {
    try {
      if (!await _rec.hasPermission()) return _MicTrouble.denied;
      await _rec.start(await _store.newPath(_childId));
      return null;
    } catch (e) {
      debugPrint('recording did not start: $e');
      return await _store.hasRoom() ? _MicTrouble.busy : _MicTrouble.full;
    }
  }

  /// ينهي التسجيل ويحفظه، أو يقول لماذا لم يُحفظ. والقديم حينها باقٍ.
  Future<_MicTrouble?> _closeMic(int ayah) async {
    try {
      await _rec.stop();
      if (await _store.keep(_childId, _surah, ayah)) return null;
    } catch (e) {
      debugPrint('recording not kept: $e');
    }
    return await _store.hasRoom() ? _MicTrouble.silent : _MicTrouble.full;
  }

  /// مقطع هذه الآية من السورة الطويلة، إن سجّل الطفل آياته كلها.
  List<int> _finishedPart(int ayah) {
    final parts = surahParts(kKnownAyahCounts[_surah] ?? 0);
    final i = parts.indexWhere((p) => ayah <= p.$2);
    if (i < 0) return const [];
    for (var a = parts[i].$1; a <= parts[i].$2; a++) {
      if (!_done.contains(a)) return const [];
    }
    return [i];
  }

  Future<void> _playOwn(int run, int ayah) async {
    final path = await _store.pathFor(_childId, _surah, ayah);
    if (run == _run) await _own.play(path);
  }

  Future<void> _playback() async {
    if (!_free) return;
    final run = ++_run;
    setState(() => _mode = _Mode.playback);
    await _playOwn(run, _ayah);
    _finish(run);
  }

  /// السورة كلها بصوت الطفل، والصفحة تمشي معه. ولمسة ثانية توقفه.
  Future<void> _playAll() async {
    if (_mode == _Mode.all) {
      _hush();
      return setState(() => _mode = _Mode.idle);
    }
    if (!_free) return;
    final run = ++_run;
    setState(() => _mode = _Mode.all);
    for (var i = 0; i < _ayahs.length; i++) {
      await _go(i);
      if (run != _run) return;
      await _playOwn(run, _ayahs[i].numberInSurah);
      if (run != _run) return;
    }
    Sfx.play(SfxSound.cheer);
    _finish(run);
  }

  Future<void> _rate(int n) async {
    final ayah = _ayah;
    await _store.rate(_childId, _surah, ayah, n);
    if (!mounted) return;
    setState(() => _stars[ayah] = n);
    if (n == 3) Sfx.play(SfxSound.cheer);
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    if (pages == null) return const Center(child: CircularProgressIndicator());
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: const Key('recite_pages'),
            controller: pages,
            physics: _still ? const NeverScrollableScrollPhysics() : null,
            itemCount: _ayahs.length,
            onPageChanged: _turned,
            itemBuilder: _ayahPage,
          ),
        ),
        PageTurner(
          name: 'recite',
          page: _page,
          count: _ayahs.length,
          label: 'الآية ${displayDigits(_page + 1)} '
              'من ${displayDigits(_ayahs.length)}',
          onGo: _still ? null : _go,
          child: _whole
              ? _WholeSurahButton(
                  playing: _mode == _Mode.all,
                  onTap: _free || _mode == _Mode.all ? _playAll : null,
                )
              : null,
        ),
      ],
    );
  }

  Widget _ayahPage(BuildContext context, int i) {
    final ayah = _ayahs[i];
    final mode = i == _page ? _mode : _Mode.idle;
    final recording = mode == _Mode.recording;
    // من يسمع السورة كلها بصوته يتابعها بعينه.
    final covered = _covered && mode != _Mode.all;
    final peek = _peek[i] ?? AyahPeek.covered;
    final band = widget.child?.band();
    return MoreBelow(
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                      color: recording
                          ? const Color(0xFFE0574F)
                          : _green.withValues(alpha: 0.3),
                      width: 3),
                ),
                child: _AyahWords(
                  ayah: ayah,
                  peek: covered ? peek : null,
                  onTap: () => setState(() => _peek[i] = peek.next(ayah.text)),
                ),
              ),
              Align(
                child: TextButton.icon(
                  key: const Key('recite_cover'),
                  style: TextButton.styleFrom(
                      foregroundColor: _green,
                      minimumSize: const Size(48, 48),
                      textStyle: const TextStyle(
                          fontFamily: 'Baloo',
                          fontSize: 16,
                          fontWeight: FontWeight.w800)),
                  onPressed: () => setState(() {
                    _covered = !_covered;
                    _peek.clear();
                  }),
                  icon: Icon(_covered
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded),
                  label:
                      Text(_covered ? 'أظهر الآيات' : 'أخفِها واقرأ من حفظك'),
                ),
              ),
              if (band != null &&
                  showsMeanings(band) &&
                  !(covered && peek != AyahPeek.open))
                AyahMeaning(surah: _surah, ayah: ayah.numberInSurah),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _RoundButton(
                    key: const Key('recite_reciter'),
                    icon: mode == _Mode.reciter
                        ? Icons.stop_rounded
                        : Icons.volume_up_rounded,
                    label: mode == _Mode.reciter ? 'إيقاف' : 'القارئ',
                    color: AppColors.gold,
                    waiting: mode == _Mode.reciter && !_sounding,
                    onTap: mode == _Mode.idle || mode == _Mode.reciter
                        ? _reciter
                        : null,
                  ),
                  _RoundButton(
                    key: const Key('recite_record'),
                    icon: recording ? Icons.stop_rounded : Icons.mic_rounded,
                    label: recording ? 'إيقاف' : 'سجّل',
                    color: const Color(0xFFE0574F),
                    big: true,
                    onTap: mode == _Mode.idle || recording ? _record : null,
                  ),
                  _RoundButton(
                    key: const Key('recite_playback'),
                    icon: mode == _Mode.playback
                        ? Icons.graphic_eq
                        : Icons.play_arrow_rounded,
                    label: 'صوتي',
                    color: _green,
                    onTap:
                        mode == _Mode.idle && _done.contains(ayah.numberInSurah)
                            ? _playback
                            : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ..._below(i, recording: recording),
            ],
          )),
    );
  }

  /// تحت الأزرار: ما يفعله الطفل الآن، أو تقييمه لتسجيله.
  List<Widget> _below(int i, {required bool recording}) {
    final ayah = _ayahs[i].numberInSurah;
    final stars = _stars[ayah] ?? 0;
    return [
      if (_trouble case final trouble? when i == _page)
        Text(
          trouble.message,
          key: Key('recite_${trouble.name}'),
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Color(0xFFB4433C),
              fontSize: 16,
              fontWeight: FontWeight.w700),
        )
      else if (recording)
        const Text('أسمعك… اقرأ الآية ثم اضغط «إيقاف»',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Color(0xFFB4433C),
                fontSize: 18,
                fontWeight: FontWeight.w800))
      else if (_done.contains(ayah)) ...[
        const Text('كيف كانت تلاوتك؟',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppColors.navy,
                fontSize: 18,
                fontWeight: FontWeight.w800)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var n = 1; n <= 3; n++)
              IconButton(
                key: Key('recite_star_$n'),
                iconSize: 46,
                padding: const EdgeInsets.all(2),
                // لقارئ الشاشة، وعند اللمس المطوّل.
                tooltip: const ['نجمة', 'نجمتان', '3 نجوم'][n - 1],
                onPressed: () => _rate(n),
                icon: StarMark(won: n <= stars, size: 46),
              ),
          ],
        ),
        if (stars > 0)
          Text(
            stars < 3
                ? 'أحسنت المحاولة، اسمع القارئ وسجّل مرة أخرى'
                : _whole
                    ? 'ما شاء الله! سجّلت السورة كلها'
                    : i == _ayahs.length - 1
                        ? 'ما شاء الله! أحسنت'
                        : 'ما شاء الله! انتقل للآية التالية',
            key: const Key('recite_feedback'),
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: _green, fontSize: 16, fontWeight: FontWeight.w700),
          ),
      ] else
        Text(
            _covered
                ? 'اضغط «سجّل» واقرأ من حفظك. إن نسيت فالمس الآية.'
                : 'اسمع القارئ أولًا، ثم اضغط «سجّل» واقرأ',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppColors.navy.withValues(alpha: 0.7),
                fontSize: 16,
                fontWeight: FontWeight.w700)),
    ];
  }
}

/// كلام الآية، ومغطّى حين يقرأ الطفل من حفظه ([peek]): لمسة تكشف أوله، ثم كله.
class _AyahWords extends StatefulWidget {
  const _AyahWords({required this.ayah, required this.peek, this.onTap});

  final Ayah ayah;
  final AyahPeek? peek;
  final VoidCallback? onTap;

  @override
  State<_AyahWords> createState() => _AyahWordsState();
}

class _AyahWordsState extends State<_AyahWords> {
  final _text = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final peek = widget.peek;
    return AyahText(
      ayahs: [widget.ayah],
      paragraph: _text,
      textKey: const Key('recite_ayah'),
      peek: peek == null ? null : (_) => peek,
      onTap: peek == null ? null : (_) => widget.onTap!(),
    );
  }
}

/// السورة كلها بصوت الطفل: يظهر حين يسجّل آخر آية بقيت.
class _WholeSurahButton extends StatelessWidget {
  const _WholeSurahButton({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: onTap == null ? 0.4 : 1,
        duration: const Duration(milliseconds: 200),
        child: Tactile(
          tapKey: const Key('recite_all'),
          color: _green,
          radius: 22,
          depth: 4,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          onTap: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(playing ? Icons.stop_rounded : Icons.headphones_rounded,
                  color: Colors.white, size: 26),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  playing ? 'إيقاف' : 'اسمع تلاوتك كلها',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
    this.big = false,
    this.waiting = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool big;

  /// ضُغط ولم يصل صوته بعد.
  final bool waiting;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: onTap == null ? 0.4 : 1,
        duration: const Duration(milliseconds: 200),
        child: Column(
          children: [
            SoundRing(
              waiting: waiting,
              child: Tactile(
                color: color,
                radius: 50,
                padding: EdgeInsets.all(big ? 24 : 16),
                onTap: onTap,
                child: Icon(icon,
                    color: AppColors.on(color),
                    size: big ? 48 : 36,
                    semanticLabel: label),
              ),
            ),
            const SizedBox(height: 6),
            // اسم الزر يقرؤه قارئ الشاشة من الزر نفسه.
            ExcludeSemantics(
              child: Text(label,
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
}
