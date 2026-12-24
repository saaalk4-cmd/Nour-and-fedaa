import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/sound_ring.dart';
import '../../core/feedback/sfx.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../data/recitation/voice.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/lesson.dart';
import '../../data/quran/quran_player.dart';
import '../../data/quran/quran_source.dart' show Ayah, kKnownAyahCounts;
import '../../domain/hifz_sky.dart' show surahParts;
import '../lesson/ayah_text.dart';
import '../lesson/meanings_view.dart';

const _green = Color(0xFF2F6B55);

/// السور التي في منهج الطفل (من دروس قسم القرآن لفئته)، بلا تكرار وبترتيب المنهج.
final reciteSurahsProvider = FutureProvider.autoDispose
    .family<List<({int surah, String title})>, AgeBand>((ref, band) async {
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

/// عدد الآيات المسجّلة لكل سورة للطفل الحالي.
final _recordedProvider = FutureProvider.autoDispose.family<Map<int, int>, int>(
    (ref, childId) =>
        ref.watch(recitationStoreProvider).recordedPerSurah(childId));

/// «سمّعني»: يختار الطفل سورة من منهجه ليسمّعها.
class ReciteSurahsScreen extends ConsumerWidget {
  const ReciteSurahsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final band = child?.band() ?? AgeBand.atfal;
    final surahs = ref.watch(reciteSurahsProvider(band));
    final recorded = child == null
        ? const <int, int>{}
        : ref.watch(_recordedProvider(child.id)).valueOrNull ?? const {};
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        title: const Text('سمّعني'),
      ),
      body: surahs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر التحميل\n$e')),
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
                  onTap: () => context.push('/recite/${s.surah}'),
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
                      if ((recorded[s.surah] ?? 0) > 0)
                        EmojiText('🎙️ ${displayDigits(recorded[s.surah]!)}',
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
class ReciteScreen extends ConsumerStatefulWidget {
  const ReciteScreen({super.key, required this.surah});

  final int surah;

  @override
  ConsumerState<ReciteScreen> createState() => _ReciteScreenState();
}

class _ReciteScreenState extends ConsumerState<ReciteScreen> {
  final _pages = PageController();
  int _page = 0;

  /// تُخفى الآيات ليقرأها الطفل من حفظه، وتظهر كل آية بعد تسجيلها.
  bool _covered = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surah = ref.watch(surahProvider(widget.surah));
    final kid = ref.watch(selectedChildProvider).valueOrNull;
    final childId = kid?.id ?? 0;
    final meanings = kid != null && showsMeanings(kid.band());
    return Scaffold(
      backgroundColor: const Color(0xFFF4FAF6),
      appBar: AppBar(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        title: Text(surah.valueOrNull?.name ?? 'سمّعني'),
      ),
      body: surah.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(
            child: Text('تعذّر تحميل السورة، تحقق من الاتصال',
                style: TextStyle(fontSize: 18))),
        data: (s) => Column(
          children: [
            Expanded(
              child: PageView.builder(
                key: const Key('recite_pages'),
                controller: _pages,
                itemCount: s.ayahs.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => _AyahRecite(
                  key: ValueKey('recite_${s.number}_$i'),
                  childId: childId,
                  surah: s.number,
                  ayah: s.ayahs[i],
                  meanings: meanings,
                  covered: _covered,
                  onCover: () => setState(() => _covered = !_covered),
                ),
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.only(bottom: 18).restingOnSystemBar(context),
              child: Text(
                'الآية ${displayDigits(_page + 1)} من ${displayDigits(s.ayahs.length)}',
                key: const Key('recite_counter'),
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Mode { idle, reciter, recording, playback }

/// لماذا لم يبدأ التسجيل.
enum _MicTrouble {
  denied('نحتاج إذن الميكروفون لتسجيل تلاوتك. اسمح به من إعدادات الهاتف.'),
  busy('تعذّر تشغيل الميكروفون. أغلق أي تطبيق يستعمله ثم حاول مرة أخرى.');

  const _MicTrouble(this.message);
  final String message;
}

class _AyahRecite extends ConsumerStatefulWidget {
  const _AyahRecite({
    super.key,
    required this.childId,
    required this.surah,
    required this.ayah,
    required this.covered,
    required this.onCover,
    this.meanings = false,
  });

  final int childId;
  final int surah;
  final Ayah ayah;
  final bool meanings;
  final bool covered;
  final VoidCallback onCover;

  int get number => ayah.numberInSurah;

  @override
  ConsumerState<_AyahRecite> createState() => _AyahReciteState();
}

class _AyahReciteState extends ConsumerState<_AyahRecite> {
  _Mode _mode = _Mode.idle;
  bool _has = false;
  int _stars = 0;
  _MicTrouble? _trouble;
  Timer? _limit;

  /// الميكروفون يفتح: لحظة، أو حتى يجيب الأهل عن الإذن.
  bool _opening = false;
  bool get _free => _mode == _Mode.idle && !_opening;
  final _text = GlobalKey();
  AyahPeek _peek = AyahPeek.covered;
  late final VoiceRecorder _rec = ref.read(voiceRecorderProvider);
  late final QuranPlayer _quran = ref.read(quranPlayerProvider);
  late final ClipPlayer _own = ref.read(clipPlayerProvider);

  /// سُمع صوت القارئ (قبله قد يكون الإنترنت بطيئًا).
  bool _sounding = false;

  /// حد أقصى للتسجيل الواحد: يكفي أطول آية ولا يملأ المساحة إن نُسي.
  static const maxSeconds = 90;

  @override
  void initState() {
    super.initState();
    _rec;
    _quran;
    _load();
  }

  @override
  void didUpdateWidget(_AyahRecite old) {
    super.didUpdateWidget(old);
    if (widget.covered != old.covered) _peek = AyahPeek.covered;
  }

  Future<void> _load() async {
    final store = ref.read(recitationStoreProvider);
    final has = await store.has(widget.childId, widget.surah, widget.number);
    final st = await store.stars(widget.childId, widget.surah, widget.number);
    if (mounted) {
      setState(() {
        _has = has;
        _stars = st;
      });
    }
  }

  @override
  void dispose() {
    _limit?.cancel();
    if (_mode == _Mode.recording) {
      unawaited(_rec.stop());
    }
    if (_mode == _Mode.reciter) unawaited(_quran.stop());
    if (_mode == _Mode.playback) unawaited(_own.stop());
    super.dispose();
  }

  /// يتلو القارئ الآية، ولمسة ثانية توقفه.
  Future<void> _reciter() async {
    if (_mode == _Mode.reciter) return _quran.stop();
    if (!_free) return;
    setState(() {
      _mode = _Mode.reciter;
      _sounding = false;
    });
    await _quran.playAll([widget.ayah.audioUrl], onAyah: (_) {
      if (mounted) setState(() => _sounding = true);
    });
    if (mounted) setState(() => _mode = _Mode.idle);
  }

  Future<void> _toggleRecord() async {
    final store = ref.read(recitationStoreProvider);
    if (_mode == _Mode.recording) {
      _limit?.cancel();
      await _rec.stop();
      final has = await store.has(widget.childId, widget.surah, widget.number);
      if (!mounted) return;
      setState(() {
        _mode = _Mode.idle;
        _has = has;
        // قرأها من حفظه: تظهر الآن ليسمع نفسه وعينه عليها.
        _peek = AyahPeek.open;
      });
      if (has) {
        Sfx.play(SfxSound.correct);
        final box = ProviderScope.containerOf(context, listen: false);
        await logHifzPractice(box, [widget.surah], parts: await _recorded());
      }
      return;
    }
    if (!_free) return;
    _opening = true;
    final trouble = await _openMic();
    _opening = false;
    // خرج الطفل والميكروفون يفتح: لا يبقى مفتوحًا بعده.
    if (!mounted) return trouble == null ? _rec.stop() : null;
    if (trouble != null) {
      setState(() => _trouble = trouble);
      return _load();
    }
    setState(() {
      _mode = _Mode.recording;
      _peek = AyahPeek.covered;
      _trouble = null;
      _stars = 0;
    });
    _limit = Timer(const Duration(seconds: maxSeconds), () {
      if (mounted && _mode == _Mode.recording) _toggleRecord();
    });
    await store.clearRating(widget.childId, widget.surah, widget.number);
  }

  /// يبدأ التسجيل، أو يقول لماذا لم يبدأ.
  Future<_MicTrouble?> _openMic() async {
    final store = ref.read(recitationStoreProvider);
    try {
      if (!await _rec.hasPermission()) return _MicTrouble.denied;
      await _rec.start(
          await store.pathFor(widget.childId, widget.surah, widget.number));
      return null;
    } catch (e) {
      debugPrint('recording did not start: $e');
      return _MicTrouble.busy;
    }
  }

  /// مقطع هذه الآية من السورة الطويلة، إن سجّل الطفل آياته كلها.
  Future<List<int>> _recorded() async {
    final store = ref.read(recitationStoreProvider);
    final parts = surahParts(kKnownAyahCounts[widget.surah] ?? 0);
    final i = parts.indexWhere((p) => widget.number <= p.$2);
    if (i < 0) return const [];
    for (var a = parts[i].$1; a <= parts[i].$2; a++) {
      if (!await store.has(widget.childId, widget.surah, a)) return const [];
    }
    return [i];
  }

  Future<void> _playback() async {
    if (!_free || !_has) return;
    setState(() => _mode = _Mode.playback);
    final path = await ref
        .read(recitationStoreProvider)
        .pathFor(widget.childId, widget.surah, widget.number);
    await _own.play(path);
    if (mounted) setState(() => _mode = _Mode.idle);
  }

  Future<void> _rate(int n) async {
    await ref
        .read(recitationStoreProvider)
        .rate(widget.childId, widget.surah, widget.number, n);
    if (!mounted) return;
    setState(() => _stars = n);
    if (n == 3) Sfx.play(SfxSound.cheer);
  }

  @override
  Widget build(BuildContext context) {
    final recording = _mode == _Mode.recording;
    return SingleChildScrollView(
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
            child: AyahText(
              ayahs: [widget.ayah],
              paragraph: _text,
              textKey: const Key('recite_ayah'),
              peek: widget.covered ? (_) => _peek : null,
              onTap: widget.covered
                  ? (_) => setState(() => _peek = _peek.next(widget.ayah.text))
                  : null,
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
              onPressed: widget.onCover,
              icon: Icon(widget.covered
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded),
              label:
                  Text(widget.covered ? 'أظهر الآيات' : 'أخفِها واقرأ من حفظك'),
            ),
          ),
          if (widget.meanings && !(widget.covered && _peek != AyahPeek.open))
            AyahMeaning(surah: widget.surah, ayah: widget.number),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundButton(
                key: const Key('recite_reciter'),
                icon: _mode == _Mode.reciter
                    ? Icons.stop_rounded
                    : Icons.volume_up_rounded,
                label: _mode == _Mode.reciter ? 'إيقاف' : 'القارئ',
                color: AppColors.gold,
                waiting: _mode == _Mode.reciter && !_sounding,
                onTap: _mode == _Mode.idle || _mode == _Mode.reciter
                    ? _reciter
                    : null,
              ),
              _RoundButton(
                key: const Key('recite_record'),
                icon: recording ? Icons.stop_rounded : Icons.mic_rounded,
                label: recording ? 'إيقاف' : 'سجّل',
                color: const Color(0xFFE0574F),
                big: true,
                onTap: _mode == _Mode.idle || recording ? _toggleRecord : null,
              ),
              _RoundButton(
                key: const Key('recite_playback'),
                icon: _mode == _Mode.playback
                    ? Icons.graphic_eq
                    : Icons.play_arrow_rounded,
                label: 'صوتي',
                color: _green,
                onTap: _mode == _Mode.idle && _has ? _playback : null,
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (_trouble case final trouble?)
            Text(
              trouble.message,
              key: Key('recite_${trouble.name}'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFB4433C), fontSize: 16),
            )
          else if (recording)
            const Text('أسمعك... اقرأ الآية ثم اضغط إيقاف',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Color(0xFFB4433C),
                    fontSize: 18,
                    fontWeight: FontWeight.w800))
          else if (_has) ...[
            const Text('كيف كانت تلاوتك؟',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 3; i++)
                  IconButton(
                    key: Key('recite_star_$i'),
                    iconSize: 46,
                    // لقارئ الشاشة، وعند اللمس المطوّل.
                    tooltip: const ['نجمة', 'نجمتان', '3 نجوم'][i - 1],
                    onPressed: () => _rate(i),
                    icon: Icon(
                      i <= _stars
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.gold,
                    ),
                  ),
              ],
            ),
            if (_stars > 0)
              Text(
                _stars == 3
                    ? 'ما شاء الله! انتقل للآية التالية'
                    : 'أحسنت المحاولة، اسمع القارئ وسجّل مرة أخرى',
                key: const Key('recite_feedback'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _green, fontSize: 16, fontWeight: FontWeight.w700),
              ),
          ] else
            Text(
                widget.covered
                    ? 'اضغط «سجّل» واقرأ من حفظك. إن نسيت فالمس الآية.'
                    : 'اسمع القارئ أولًا، ثم اضغط «سجّل» واقرأ',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.navy.withValues(alpha: 0.7),
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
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
                    color: Colors.white,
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
