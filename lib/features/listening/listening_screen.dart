import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/listening/listening_player.dart';
import '../../data/providers.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/listening.dart';
import '../hifz/lantern.dart';
import '../stories/story_cover.dart';
import 'moon.dart';

/// «ركن الاستماع»: سور بصوت القارئ وقصص بصوت الراوي قبل النوم. القمر يشغّل
/// ويوقف، والصوت يكمل والشاشة مطفأة حتى ينتهي وقته. ومن خرج من هنا سكت.
class ListeningScreen extends ConsumerStatefulWidget {
  const ListeningScreen({super.key});

  @override
  ConsumerState<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends ConsumerState<ListeningScreen> {
  // حد الوقت اليومي للشاشة، وهذه تُطفأ.
  late final UsagePause _childTime;

  /// يتوقف وحده بعدها. null حتى يُقرأ آخر ما اختير.
  int? _minutes;

  @override
  void initState() {
    super.initState();
    _childTime = ref.read(usagePauseProvider)..hold();
  }

  @override
  void dispose() {
    _childTime.release();
    super.dispose();
  }

  void _stopAfter(int minutes) {
    setState(() => _minutes = minutes);
    ref.read(listeningProvider.notifier).stopAfter(Duration(minutes: minutes));
    ref.read(settingsRepositoryProvider).setListeningMinutes(minutes).ignore();
  }

  /// يشغّل [piece] وما بعدها، ومن لمس ما يسمعه الآن أوقفه ثم أكمله.
  void _tap(ListeningShelf shelf, Piece piece) {
    final now = ref.read(listeningProvider);
    final player = ref.read(listeningProvider.notifier);
    if (now.running && now.now == piece) {
      return now.step == ListeningStep.playing
          ? player.pause()
          : player.resume();
    }
    final (queue, at) = shelf.from(piece);
    player.play(queue, at: at, stopAfter: Duration(minutes: _minutes!));
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final pieces = ref.watch(listeningShelfProvider);
    final shelf = pieces.valueOrNull;
    final now = ref.watch(listeningProvider);
    final words = child?.band() != AgeBand.buraem;
    final piece = now.now ?? shelf?.first;
    final saved = ref.watch(listeningMinutesProvider);
    if (!saved.isLoading) _minutes ??= saved.valueOrNull ?? 30;
    final minutes = _minutes;
    return _SleepyLight(
      on: now.step == ListeningStep.playing,
      child: Scaffold(
        backgroundColor: NightSky.gradient.colors.last,
        appBar: AppBar(
          // لون أعلى السماء نفسه، فلا يظهر فاصل بين الشريط والسماء.
          backgroundColor: NightSky.gradient.colors.first,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          foregroundColor: AppColors.cream,
          title: words ? const Text('ركن الاستماع') : null,
        ),
        body: NightSky(
          // تحت القمر ما يُسمع ووقت توقفه: لا نجمة بين كلامهما.
          words: const Rect.fromLTRB(0.08, 0.38, 0.92, 0.72),
          child: shelf == null || minutes == null
              ? NotYet([pieces], night: true)
              : piece == null
                  ? const Center(
                      child: Mascot(pose: MascotPose.sleep, light: 0.6))
                  : words
                      ? ListView(
                          padding: const EdgeInsets.fromLTRB(16, 24, 16, 28)
                              .clearOfSystemBar(context),
                          children: [
                            _controls(shelf, piece, now),
                            const SizedBox(height: 18),
                            Text(piece.title,
                                key: const Key('listen_title'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Color(0xFFFFE9BE),
                                    fontSize: 26,
                                    height: 1.4,
                                    fontWeight: FontWeight.w800)),
                            _Status(now),
                            const SizedBox(height: 16),
                            _StopTime(
                                until: now.running ? now.until : null,
                                minutes: minutes,
                                onPick: _stopAfter),
                            if (shelf.stories.isNotEmpty)
                              _Shelf(
                                  title: 'القصص',
                                  pieces: shelf.stories,
                                  chosen: piece,
                                  onTap: (p) => _tap(shelf, p)),
                            if (shelf.surahs.isNotEmpty)
                              _Shelf(
                                  title: 'السور',
                                  pieces: shelf.surahs,
                                  chosen: piece,
                                  childId: child!.id,
                                  onTap: (p) => _tap(shelf, p)),
                          ],
                        )
                      : Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16)
                                .clearOfSystemBar(context),
                            child: Column(
                              children: [
                                _controls(shelf, piece, now, toddler: true),
                                _Status(now, words: false),
                              ],
                            ),
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _controls(ListeningShelf shelf, Piece piece, Listening now,
          {bool toddler = false}) =>
      _Controls(
        now: now,
        piece: piece,
        toddler: toddler,
        onMoon: () => _tap(shelf, piece),
        onNext: () => ref.read(listeningProvider.notifier).next(),
        onRepeat: () =>
            ref.read(listeningProvider.notifier).repeat(!now.repeat),
      );
}

/// القمر، وعلى جانبيه «كرّرها» و«التالي»، من اليسار إلى اليمين كأزرار الصوت في
/// كل مكان. وللبراعم قمر أكبر، والزران تحته.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.now,
    required this.piece,
    required this.toddler,
    required this.onMoon,
    required this.onNext,
    required this.onRepeat,
  });

  final Listening now;
  final Piece piece;
  final bool toddler;
  final VoidCallback onMoon;
  final VoidCallback onNext;
  final VoidCallback onRepeat;

  @override
  Widget build(BuildContext context) {
    final repeat = _button('listen_repeat', Icons.repeat_one_rounded,
        now.repeat ? 'لا تكرّرها' : 'كرّرها', onRepeat,
        on: now.repeat);
    final next = Visibility(
      visible: now.running,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: _button('listen_next', Icons.skip_next_rounded, 'التالي', onNext),
    );
    return LayoutBuilder(
      builder: (context, box) => toddler
          ? Column(
              children: [
                _moon(min(300, box.maxWidth * 0.8)),
                const SizedBox(height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  textDirection: TextDirection.ltr,
                  children: [repeat, const SizedBox(width: 44), next],
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              textDirection: TextDirection.ltr,
              children: [
                repeat,
                _moon(min(208, box.maxWidth - 2 * _side - 24)),
                next,
              ],
            ),
    );
  }

  double get _side => toddler ? 76 : 56;

  /// والفانوس بجانبه، ينام حين يبدأ الصوت.
  Widget _moon(double size) => Stack(
        clipBehavior: Clip.none,
        children: [
          _Moon(size: size, now: now, piece: piece, onTap: onMoon),
          Positioned(
            left: -size * 0.14,
            bottom: -size * 0.09,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Mascot(
                    size: size * 0.42,
                    pose: now.running || now.step == ListeningStep.ended
                        ? MascotPose.sleep
                        : MascotPose.wave,
                    light: 0.8),
              ),
            ),
          ),
        ],
      );

  Widget _button(String key, IconData icon, String label, VoidCallback onTap,
          {bool on = false}) =>
      Semantics(
        container: true,
        button: true,
        label: label,
        child: Bouncy(
          child: GestureDetector(
            key: Key(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: _side,
              height: _side,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    on ? AppColors.gold : Colors.white.withValues(alpha: 0.1),
                border: Border.all(
                    color: on
                        ? const Color(0xFFFFE9BE)
                        : Colors.white.withValues(alpha: 0.18)),
              ),
              child: Icon(icon,
                  color: on ? AppColors.navy : AppColors.cream,
                  size: _side * 0.54),
            ),
          ),
        ),
      );
}

class _Moon extends StatelessWidget {
  const _Moon({
    required this.size,
    required this.now,
    required this.piece,
    required this.onTap,
  });

  final double size;
  final Listening now;
  final Piece piece;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playing = now.step == ListeningStep.playing;
    return Semantics(
      container: true,
      button: true,
      label: '${playing ? 'إيقاف' : 'تشغيل'} ${piece.title}',
      child: Bouncy(
        child: GestureDetector(
          key: const Key('listen_moon'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ExcludeSemantics(
            child: Breathing(
              amount: playing ? 0.035 : 0,
              period: const Duration(milliseconds: 2600),
              child: SizedBox.square(
                dimension: size,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: now.running ? now.heard : 0),
                  duration: const Duration(milliseconds: 700),
                  builder: (_, heard, icon) => CustomPaint(
                      painter: MoonPainter(heard: heard), child: icon),
                  child: Center(
                    child: playing && now.waiting
                        ? SizedBox.square(
                            dimension: size * 0.24,
                            child: const CircularProgressIndicator(
                                color: AppColors.navy, strokeWidth: 5))
                        : Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: AppColors.navy,
                            size: size * 0.4),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ما يجري الآن في سطر. والبراعم يرون علامة انقطاع الإنترنت وحدها.
class _Status extends StatelessWidget {
  const _Status(this.now, {this.words = true});

  final Listening now;
  final bool words;

  String get _line => switch (now.step) {
        ListeningStep.ready => 'اضغط على القمر، أو اختر ما تسمعه.',
        ListeningStep.playing => now.waiting
            ? 'لحظة، الصوت في الطريق…'
            : 'يمكنك إطفاء الشاشة، والصوت يكمل.',
        ListeningStep.paused => 'متوقف الآن. اضغط على القمر ليكمل.',
        ListeningStep.ended => DayPart.now == DayPart.night
            ? 'انتهى الاستماع. ليلة سعيدة!'
            : 'انتهى الاستماع.',
        ListeningStep.failed =>
          'تعذّر الصوت. التلاوة تحتاج إلى الإنترنت أول مرة، ثم تُسمع بدونه.',
      };

  @override
  Widget build(BuildContext context) {
    final offline = now.step == ListeningStep.failed;
    if (!words) {
      return offline
          ? Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Icon(Icons.wifi_off_rounded,
                  color: AppColors.cream, size: 52, semanticLabel: _line),
            )
          : const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          if (offline)
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Icon(Icons.wifi_off_rounded,
                  color: AppColors.cream, size: 32),
            ),
          Text(_line,
              key: const Key('listen_status'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 17,
                  height: 1.5,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// متى يتوقف وحده: ثلاثة اختيارات، وحين يُسمع تُكتب ساعة التوقف.
class _StopTime extends StatelessWidget {
  const _StopTime(
      {required this.until, required this.minutes, required this.onPick});

  final DateTime? until;
  final int minutes;
  final ValueChanged<int> onPick;

  static String _clock(DateTime t) => displayDigits(
      '${(t.hour + 11) % 12 + 1}:${'${t.minute}'.padLeft(2, '0')}');

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Column(
          children: [
            Text(
                until == null
                    ? 'يتوقف وحده بعد'
                    : 'يتوقف وحده نحو الساعة ${_clock(until!)}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.cream,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final m in SettingsRepository.listeningChoices)
                  Expanded(child: _pill(m, on: m == minutes)),
              ],
            ),
          ],
        ),
      );

  Widget _pill(int m, {required bool on}) => Semantics(
        container: true,
        button: true,
        selected: on,
        child: GestureDetector(
          key: Key('listen_$m'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onPick(m),
          child: Container(
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.gold : Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(24),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${displayDigits(m)} دقيقة',
                  style: TextStyle(
                      color: on ? AppColors.navy : AppColors.cream,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      );
}

/// رفّ يُمرَّر بالعرض: القصص بأغلفتها، أو السور بفوانيسها كما في «سماء حفظي».
class _Shelf extends ConsumerStatefulWidget {
  const _Shelf({
    required this.title,
    required this.pieces,
    required this.chosen,
    required this.onTap,
    this.childId,
  });

  final String title;
  final List<Piece> pieces;
  final Piece chosen;
  final ValueChanged<Piece> onTap;

  /// لنور فوانيسه.
  final int? childId;

  @override
  ConsumerState<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends ConsumerState<_Shelf> {
  final _at = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bring(Duration.zero);
  }

  @override
  void didUpdateWidget(_Shelf old) {
    super.didUpdateWidget(old);
    if (old.chosen != widget.chosen) _bring(const Duration(milliseconds: 500));
  }

  /// يُمرَّر هذا الرفّ وحده حتى يظهر المختار، ولا تتحرك الصفحة.
  void _bring(Duration time) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final it = _at.currentContext;
        if (it == null) return;
        Scrollable.of(it).position.ensureVisible(it.findRenderObject()!,
            alignment: 0.5, duration: time, curve: Curves.easeInOut);
      });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title,
                style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final p in widget.pieces) _item(p)],
              ),
            ),
          ],
        ),
      );

  Widget _item(Piece piece) {
    final on = piece == widget.chosen;
    final sky = widget.childId == null
        ? null
        : ref.watch(hifzSkyProvider(widget.childId!)).valueOrNull;
    const style =
        TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w800);
    const around = 2 * (4.0 + 6.0);
    final (width, picture, name) = switch (piece) {
      SurahPiece(:final surah, :final name) => (
          // اسم السورة في سطر واحد مهما كبر الخط: الرفّ يُمرَّر.
          max(76.0, textWidth(context, name, style).ceilToDouble() + around),
          SurahLantern(
              glow: on ? 1 : sky?.bySurah(surah)?.glow ?? 0, width: 46),
          name,
        ),
      StoryPiece(:final story) => (
          68 * (1 + textGrowth(context)),
          Container(
            height: 100,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21),
              border: Border.all(
                  color: on ? AppColors.gold : Colors.transparent, width: 3),
            ),
            child: SizedBox.expand(child: StoryCover(story: story)),
          ),
          story.title,
        ),
    };
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: piece.title,
      child: Bouncy(
        child: GestureDetector(
          key: Key('listen_${piece.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onTap(piece),
          child: ExcludeSemantics(
            child: Container(
              key: on ? _at : null,
              width: width,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  picture,
                  const SizedBox(height: 6),
                  Container(
                    padding: roomForMarks(context, [name], style, 1) +
                        const EdgeInsets.symmetric(horizontal: 6),
                    decoration: on
                        ? BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(12))
                        : null,
                    child: Text(name,
                        textAlign: TextAlign.center,
                        style: style.copyWith(
                            color:
                                on ? AppColors.navy : const Color(0xFFFFE9BE))),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// تُعتم الشاشة بعد [after] بلا لمس، فلا تضيء لطفل في فراشه إلى أن يطفئها
/// الهاتف. وأول لمسة تنيرها ولا تضغط ما تحتها.
class _SleepyLight extends StatefulWidget {
  const _SleepyLight({required this.on, required this.child});

  final bool on;
  final Widget child;

  static const after = Duration(seconds: 12);

  @override
  State<_SleepyLight> createState() => _SleepyLightState();
}

class _SleepyLightState extends State<_SleepyLight> {
  Timer? _wait;
  bool _dark = false;

  @override
  void didUpdateWidget(_SleepyLight old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _light();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _light() {
    _wait?.cancel();
    _wait = widget.on
        ? Timer(_SleepyLight.after, () => setState(() => _dark = true))
        : null;
    if (_dark) setState(() => _dark = false);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _light(),
        child: Stack(
          children: [
            // السماء والقمر يسكنان في الظلام، فترتاح البطارية.
            TickerMode(enabled: !_dark, child: widget.child),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_dark,
                child: AnimatedOpacity(
                  key: const Key('listen_dark'),
                  opacity: _dark ? 0.86 : 0,
                  duration: Duration(milliseconds: _dark ? 2000 : 250),
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ),
          ],
        ),
      );
}
