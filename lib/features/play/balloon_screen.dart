import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/entry_card.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/speak_button.dart';
import '../../core/widgets/stars_won.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/world_sky.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/balloon_game.dart';
import '../../domain/letter_sounds.dart';

/// المستوى المناسب لعمر الطفل أول مرة.
BalloonLevel balloonLevelFor(AgeBand? band) => switch (band) {
      AgeBand.buraem || null => BalloonLevel.easy,
      AgeBand.atfal => BalloonLevel.medium,
      _ => BalloonLevel.hard,
    };

/// ألوان البالونات، والحرف عليها أبيض يُقرأ حتى على لمعتها.
const _palette = [
  Color(0xFFE0485A),
  Color(0xFFC95F12),
  Color(0xFF1F8A57),
  Color(0xFF2F7FD8),
  Color(0xFF8A5BD6),
  Color(0xFFD9488F),
];

Color _colorOf(int i) => _palette[i % _palette.length];

/// رمز كل مستوى بلا كلمات: نبتة، فرع، شجرة (مثل لعبة الذاكرة).
String _levelIcon(BalloonLevel l) => switch (l) {
      BalloonLevel.easy => '🌱',
      BalloonLevel.medium => '🌿',
      BalloonLevel.hard => '🌳',
    };

/// ارتفاع جسم البالون إلى عرضه، وارتفاعه كله بالخيط.
const _bodyRatio = 1.18;
const _fullRatio = 1.62;

/// مدخل «بالونات الحروف» في قسم العربية، تحت «أكتب الحروف».
class BalloonEntryTile extends StatelessWidget {
  const BalloonEntryTile({super.key, this.compact = false});

  /// بطاقة صغيرة في صف المداخل (قسم العربية للأطفال والناشئة).
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? EntryCard(
          tapKey: const Key('open_balloons_arabic'),
          color: const Color(0xFFD9488F),
          emoji: '🎈',
          first: 'بالونات',
          second: 'الحروف',
          onTap: () => context.push('/balloons'),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Tactile(
            tapKey: const Key('open_balloons_arabic'),
            color: const Color(0xFFD9488F),
            onTap: () => context.push('/balloons'),
            child: const Row(
              children: [
                EmojiOrText('🎈', size: 34),
                SizedBox(width: 12),
                Expanded(
                  child: Text('أفرقع بالونات الحروف',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800)),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: Colors.white, size: 34),
              ],
            ),
          ),
        );
}

/// «بالونات الحروف»: بالونات تصعد في السماء عليها حروف، والطفل يفرقع
/// بالونات الحرف المطلوب. لا وقت ولا خسارة: ما يطير يأتي غيره.
class BalloonGameScreen extends ConsumerStatefulWidget {
  const BalloonGameScreen({super.key, this.seed});

  /// للاختبارات: البالونات نفسها في كل تشغيل.
  final int? seed;

  @override
  ConsumerState<BalloonGameScreen> createState() => _BalloonState();
}

class _BalloonState extends ConsumerState<BalloonGameScreen>
    with SingleTickerProviderStateMixin {
  late final Random _rnd = widget.seed == null ? Random() : Random(widget.seed);
  late final Ticker _ticker = createTicker(_onTick);

  /// يتغير كل إطار، فيُعاد رسم السماء وحدها لا الشاشة كلها.
  final _frame = ValueNotifier<int>(0);
  Duration _last = Duration.zero;

  BalloonRound? _round;
  BalloonBook? _book;

  /// الدور الذي نُطق حرفه: يُسمع الحرف مرة أول كل دور.
  BalloonRound? _spoken;
  LessonAudio? _audio;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _audio?.stop();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// صوت الحرف: «بَطَّةٌ... بَ، بَ، بَ»، لمن لا يقرأ بعد.
  void _say(String letter) {
    final clip = letterSoundClip(letter);
    if (clip == null) return;
    final audio = _audio ?? ref.read<LessonAudio>(lessonAudioProvider);
    _audio = audio;
    audio.playAsset(clip);
  }

  /// يُنطق حرف الدور الجديد بعد رسمه، مرة واحدة.
  void _sayOnce(BalloonRound r) {
    if (identical(r, _spoken)) return;
    _spoken = r;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_round, r)) _say(r.letter);
    });
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final r = _round;
    if (r == null) return;
    r.tick(dt);
    _frame.value++;
    // انتهى الدور وطارت البالونات الباقية: لا داعي لرسم إطارات بلا حركة.
    if (r.done && r.balloons.isEmpty) _ticker.stop();
  }

  BalloonRound _deal(BalloonLevel l, {String? avoid}) =>
      BalloonRound.start(l, avoid: avoid, random: _rnd);

  void _start(BalloonLevel l) {
    Sfx.play(SfxSound.step);
    setState(() => _round = _deal(l, avoid: _round?.letter));
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _pop(Balloon b, int? childId) {
    final r = _round;
    if (r == null) return;
    switch (r.pop(b.id)) {
      case PopResult.ignored:
        return;
      case PopResult.miss:
        Sfx.play(SfxSound.tap);
        _frame.value++;
      case PopResult.hit:
        Sfx.play(SfxSound.pop);
        if (r.done) {
          Sfx.play(SfxSound.cheer);
          if (childId != null) {
            final book = _book!.record(r.level, r.stars);
            _book = book;
            ref
                .read(settingsRepositoryProvider)
                .write(BalloonBook.key(childId), book.encode())
                .catchError((Object _) {});
          }
        }
        setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final kept = ref.watch(savedForChildProvider(BalloonBook.key));
    final part = DayPart.now;
    // المستوى الأول حسب العمر، وعليه نجومه من قبل: ننتظرهما قبل أول دور.
    if (_book == null && kept.unread) {
      return Scaffold(
        backgroundColor: WorldSky.base(part),
        appBar: AppBar(
          backgroundColor: WorldSky.base(part).withValues(alpha: 0),
          surfaceTintColor: Colors.transparent,
          foregroundColor: WorldSky.ink(part),
        ),
        body: NotYet([kept], night: part.dark),
      );
    }
    final (child, saved) = kept.valueOrNull ?? (null, null);
    final book = _book ??= BalloonBook.decode(saved);
    final band = child?.band();
    final textFree = band == AgeBand.buraem;
    final r = _round ??= _deal(balloonLevelFor(band));
    _sayOnce(r);
    return Scaffold(
      backgroundColor: WorldSky.base(part),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: WorldSky.base(part).withValues(alpha: 0),
        surfaceTintColor: Colors.transparent,
        foregroundColor: WorldSky.ink(part),
        title: textFree ? null : const Text('بالونات الحروف'),
      ),
      body: WorldSky(
        part: part,
        // العنوان في الوسط: الشمس على الجانب.
        sunX: 0.13,
        child: ConfettiBurst(
          key: ValueKey('balloon_confetti_${r.hashCode}_${r.done}'),
          play: r.done,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Row(
                    children: [
                      for (final l in BalloonLevel.values) ...[
                        Expanded(
                          child: _LevelChip(
                            level: l,
                            selected: l == r.level,
                            stars: book.starsOf(l),
                            onTap: () => _start(l),
                          ),
                        ),
                        if (l != BalloonLevel.values.last)
                          const SizedBox(width: 10),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _TargetCard(
                    round: r,
                    textFree: textFree,
                    onSpeak: () => _say(r.letter),
                  ),
                ),
                const SizedBox(height: 8),
                _Progress(round: r),
                Expanded(
                  child: _Field(
                    round: r,
                    frame: _frame,
                    onPop: (b) => _pop(b, child?.id),
                  ),
                ),
                if (r.done)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: _DonePanel(
                      stars: r.stars,
                      onAgain: () => _start(r.level),
                      onHarder: r.level == BalloonLevel.hard
                          ? null
                          : () =>
                              _start(BalloonLevel.values[r.level.index + 1]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// السماء التي تصعد فيها البالونات؛ تُرسم من جديد كل إطار.
class _Field extends StatelessWidget {
  const _Field({
    required this.round,
    required this.frame,
    required this.onPop,
  });

  final BalloonRound round;
  final Listenable frame;
  final ValueChanged<Balloon> onPop;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        key: const Key('balloon_field'),
        builder: (context, box) => AnimatedBuilder(
          animation: frame,
          builder: (context, _) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            final bw = (w * round.level.size).clamp(58.0, 124.0);
            final clock = round.clock;
            double topOf(Balloon b) => b.y * h - bw * _bodyRatio / 2;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final b in round.balloons)
                  Positioned(
                    // تمايل خفيف يمينًا ويسارًا كأن النسيم يحركه.
                    left:
                        (b.x + sin(clock * 1.3 + b.phase) * 0.015) * w - bw / 2,
                    top: topOf(b),
                    width: bw,
                    height: bw * _fullRatio,
                    child: _Leaving(
                      above: -topOf(b),
                      child: _BalloonView(
                        key: Key('balloon_${b.target ? 't' : 'x'}_${b.id}'),
                        balloon: b,
                        clock: clock,
                        width: bw,
                        onPop: () => onPop(b),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

/// يذوب البالون في آخر السماء وهو يغادرها، ولا يُقطع بخط مستقيم. و[above] ما
/// خرج منه فوقها، بالنقاط.
class _Leaving extends StatelessWidget {
  const _Leaving({required this.above, required this.child});

  final double above;
  final Widget child;

  static const _haze = 30.0;

  @override
  Widget build(BuildContext context) => above <= -_haze
      ? child
      : ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (box) => LinearGradient(
            begin: FractionalOffset(0.5, above / box.height),
            end: FractionalOffset(0.5, (above + _haze) / box.height),
            colors: const [Colors.transparent, Colors.white],
          ).createShader(box),
          child: child,
        );
}

class _BalloonView extends StatelessWidget {
  const _BalloonView({
    super.key,
    required this.balloon,
    required this.clock,
    required this.width,
    required this.onPop,
  });

  final Balloon balloon;
  final double clock;
  final double width;
  final VoidCallback onPop;

  @override
  Widget build(BuildContext context) {
    final b = balloon;
    final color = _colorOf(b.color);
    final size = Size(width, width * _fullRatio);
    final bodyH = width * _bodyRatio;
    if (b.popped) {
      final t = ((clock - b.poppedAt!) / BalloonRound.popTime).clamp(0.0, 1.0);
      return IgnorePointer(
        child:
            CustomPaint(size: size, painter: _BurstPainter(color: color, t: t)),
      );
    }
    var angle = 0.0;
    final wrong = b.wrongAt;
    if (wrong != null && clock - wrong < BalloonRound.shakeTime) {
      final a = clock - wrong;
      angle = sin(a * 38) * 0.2 * (1 - a / BalloonRound.shakeTime);
    }
    return Transform.rotate(
      angle: angle,
      // يهتز من عقدته كالبالون الحقيقي.
      alignment: const Alignment(0, _bodyRatio / _fullRatio * 2 - 1),
      child: Stack(
        children: [
          CustomPaint(size: size, painter: _BalloonPainter(color: color)),
          Positioned(
            left: 0,
            top: 0,
            width: width,
            height: bodyH,
            child: Semantics(
              label: 'بالون عليه ${b.glyph}',
              button: true,
              onTap: onPop,
              excludeSemantics: true,
              // عند اللمس مباشرة، بلا انتظار رفع الإصبع: البالون يتحرك.
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => onPop(),
                child: Padding(
                  padding: EdgeInsets.only(bottom: bodyH * 0.1),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        b.glyph,
                        textDirection: TextDirection.rtl,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: width * 0.48,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          shadows: const [
                            Shadow(
                                color: Color(0x66000000),
                                blurRadius: 3,
                                offset: Offset(0, 1.5)),
                          ],
                        ),
                      ),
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
}

/// بالون لامع بعقدة وخيط. [outline] للبالون الذي لم يُفرقع بعد في العدّاد.
class _BalloonPainter extends CustomPainter {
  const _BalloonPainter({required this.color, this.outline = false});

  final Color color;
  final bool outline;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final bh = w * _bodyRatio;
    final body = Path()
      ..moveTo(w / 2, 0)
      ..cubicTo(w * 1.03, 0, w * 1.04, bh * 0.66, w / 2, bh)
      ..cubicTo(-w * 0.04, bh * 0.66, -w * 0.03, 0, w / 2, 0)
      ..close();
    final knot = Path()
      ..moveTo(w / 2, bh - 2)
      ..lineTo(w / 2 + w * 0.07, bh + w * 0.08)
      ..lineTo(w / 2 - w * 0.07, bh + w * 0.08)
      ..close();
    if (outline) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, w * 0.07)
        ..color = AppColors.navy.withValues(alpha: 0.22);
      canvas.drawPath(body, p);
      canvas.drawPath(knot, p..style = PaintingStyle.fill);
      return;
    }
    final dark = Color.lerp(color, Colors.black, 0.18)!;
    final string = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, w * 0.018)
      ..color = const Color(0xCC8A93A8);
    final top = bh + w * 0.08;
    canvas.drawPath(
      Path()
        ..moveTo(w / 2, top)
        ..quadraticBezierTo(w * 0.58, top + (size.height - top) * 0.35, w / 2,
            top + (size.height - top) * 0.65)
        ..quadraticBezierTo(
            w * 0.42, top + (size.height - top) * 0.85, w * 0.52, size.height),
      string,
    );
    canvas.drawShadow(body, Colors.black, 3, false);
    canvas.drawPath(
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.0,
          colors: [Color.lerp(color, Colors.white, 0.22)!, color, dark],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, bh)),
    );
    canvas.drawPath(knot, Paint()..color = dark);
    // لمعة بيضاء أعلى البالون.
    canvas.save();
    canvas.translate(w * 0.3, bh * 0.22);
    canvas.rotate(-0.5);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.13, height: bh * 0.2),
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BalloonPainter old) =>
      old.color != color || old.outline != outline;
}

/// انفجار البالون: قطع ملونة تتطاير وحلقة تتسع ثم تختفي.
class _BurstPainter extends CustomPainter {
  const _BurstPainter({required this.color, required this.t});

  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final c = Offset(w / 2, w * _bodyRatio * 0.45);
    final fade = 1 - t;
    canvas.drawCircle(
      c,
      w * (0.2 + 0.35 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.05 * fade
        ..color = color.withValues(alpha: 0.6 * fade),
    );
    final piece = Paint()..color = color.withValues(alpha: fade);
    final spark = Paint()..color = AppColors.gold.withValues(alpha: fade);
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5 + 0.3;
      final r = w * (0.18 + 0.42 * Curves.easeOut.transform(t));
      final p = c + Offset(cos(a), sin(a)) * r;
      canvas.drawCircle(p, w * 0.055 * fade + 0.5, i.isEven ? piece : spark);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.color != color;
}

/// بطاقة الحرف المطلوب أعلى السماء.
class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.round,
    required this.textFree,
    required this.onSpeak,
  });

  final BalloonRound round;
  final bool textFree;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final r = round;
    final hint = r.done
        ? 'أحسنت! فرقعت كل بالونات الحرف'
        : r.level.forms
            ? 'فرقعه في أول الكلمة ووسطها وآخرها'
            : 'فرقع البالونات التي عليها هذا الحرف';
    final letter = Text(
      r.letter,
      key: const Key('balloon_letter'),
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
          color: AppColors.navy,
          fontSize: 50,
          height: 1.25,
          fontWeight: FontWeight.w800),
    );
    return Semantics(
      container: true,
      label: 'الحرف المطلوب ${r.letter}',
      child: Container(
        key: const Key('balloon_target'),
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 3),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.14),
                blurRadius: 8,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisAlignment:
              textFree ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            // زر السماعة يعيد صوت الحرف: «بَطَّةٌ... بَ، بَ، بَ».
            SpeakButton(
                key: const Key('balloon_speak'),
                onTap: onSpeak,
                size: textFree ? 30 : 24),
            const SizedBox(width: 12),
            letter,
            if (!textFree) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(hint,
                        key: const Key('balloon_hint'),
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    if (r.level.forms)
                      Text(r.targetGlyphs.skip(1).join('   '),
                          key: const Key('balloon_forms'),
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                              color: Color(0xFF8A5BD6),
                              fontSize: 24,
                              height: 1.3,
                              fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// عدّاد بالونات صغيرة تتلون كلما فرقع الطفل بالونًا صحيحًا.
class _Progress extends StatelessWidget {
  const _Progress({required this.round});

  final BalloonRound round;

  @override
  Widget build(BuildContext context) {
    final goal = round.level.goal;
    final hits = min(round.hits, goal);
    return Semantics(
      container: true,
      label: 'فرقعت ${displayDigits(hits)} من ${displayDigits(goal)}',
      child: Row(
        key: const Key('balloon_progress'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < goal; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: i < hits
                  ? PopIn(
                      child: CustomPaint(
                          size: const Size(18, 18 * _fullRatio),
                          painter: _BalloonPainter(color: _colorOf(i))))
                  : const CustomPaint(
                      size: Size(18, 18 * _fullRatio),
                      painter: _BalloonPainter(
                          color: AppColors.navy, outline: true)),
            ),
        ],
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.level,
    required this.selected,
    required this.stars,
    required this.onTap,
  });

  final BalloonLevel level;
  final bool selected;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: switch (level) {
          BalloonLevel.easy => 'سهل',
          BalloonLevel.medium => 'متوسط',
          BalloonLevel.hard => 'صعب',
        },
        selected: selected,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          tapKey: Key('balloon_level_${level.name}'),
          color: selected ? const Color(0xFF2F7FD8) : Colors.white,
          gradient: selected,
          radius: 20,
          depth: 5,
          padding: const EdgeInsets.symmetric(vertical: 6),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmojiOrText(_levelIcon(level), size: 28),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 1; s <= 3; s++)
                    StarMark(
                        won: s <= stars,
                        size: 14,
                        empty: selected ? Colors.white : null),
                ],
              ),
            ],
          ),
        ),
      );
}

class _DonePanel extends StatelessWidget {
  const _DonePanel({
    required this.stars,
    required this.onAgain,
    required this.onHarder,
  });

  final int stars;
  final VoidCallback onAgain;
  final VoidCallback? onHarder;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('balloon_done'),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F6DC),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.leaf, width: 2),
        ),
        child: Row(
          children: [
            const Mascot(size: 58, pose: MascotPose.cheer),
            const SizedBox(width: 6),
            Expanded(child: StarsWon(stars)),
            _PanelButton(
              key: const Key('balloon_again'),
              icon: Icons.refresh_rounded,
              label: 'حرف جديد',
              color: AppColors.pink,
              onTap: onAgain,
            ),
            if (onHarder != null) ...[
              const SizedBox(width: 8),
              _PanelButton(
                key: const Key('balloon_harder'),
                icon: Icons.trending_up_rounded,
                label: 'مستوى أصعب',
                color: const Color(0xFF2F7FD8),
                onTap: onHarder!,
              ),
            ],
          ],
        ),
      );
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          color: color,
          radius: 40,
          depth: 6,
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Icon(icon, color: Colors.white, size: 30),
        ),
      );
}

/// ثلاثة بالونات صغيرة على بطاقة «ركن اللعب».
class BalloonPeek extends StatelessWidget {
  const BalloonPeek({super.key});

  @override
  Widget build(BuildContext context) {
    Widget one(String l, int color, double lift, double angle) =>
        Transform.translate(
          offset: Offset(0, -lift),
          child: Transform.rotate(
            angle: angle,
            child: SizedBox(
              width: 34,
              height: 34 * _fullRatio,
              child: Stack(
                children: [
                  CustomPaint(
                      size: const Size(34, 34 * _fullRatio),
                      painter: _BalloonPainter(color: _colorOf(color))),
                  SizedBox(
                    width: 34,
                    height: 34 * _bodyRatio * 0.9,
                    child: Center(
                      child: Text(l,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              height: 1.2,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        one('ب', 0, 2, -0.12),
        const SizedBox(width: 4),
        one('ت', 3, 8, 0),
        const SizedBox(width: 4),
        one('ث', 2, 0, 0.12),
      ],
    );
  }
}
