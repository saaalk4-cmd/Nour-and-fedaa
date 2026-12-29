import '../feedback/sfx.dart';
import 'emoji3d.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// قصاصات ملوّنة تتطاير مرة واحدة فوق ما تحتها: لحظة فرح عند الإنجاز.
/// لا تعترض اللمس، وتختفي وحدها، وتُلغى إن طلب الجهاز تقليل الحركة.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({
    super.key,
    required this.child,
    this.play = true,
    this.count = 70,
    this.duration = const Duration(milliseconds: 1800),
  });

  final Widget child;
  final bool play;
  final int count;
  final Duration duration;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _Piece {
  _Piece(Random r)
      : angle = -pi / 2 + (r.nextDouble() - 0.5) * pi * 0.9,
        speed = 0.55 + r.nextDouble() * 0.6,
        spin = (r.nextDouble() - 0.5) * 12,
        size = 6 + r.nextDouble() * 7,
        round = r.nextBool(),
        color = _colors[r.nextInt(_colors.length)];

  static const _colors = [
    AppColors.gold,
    AppColors.terracotta,
    AppColors.leaf,
    AppColors.sun,
    AppColors.rose,
    AppColors.teal,
  ];

  final double angle, speed, spin, size;
  final bool round;
  final Color color;
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);
  // بذرة ثابتة: نفس الشكل كل مرة، فلا «حظ» ولا مفاجأة غير متوقعة.
  late final List<_Piece> _pieces = [
    for (var i = 0; i < widget.count; i++) _Piece(Random(7 + i)),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.play && !reduce && !_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => _c.value == 0 || _c.value == 1
                  ? const SizedBox.shrink()
                  : CustomPaint(
                      key: const Key('confetti'),
                      painter: _ConfettiPainter(_pieces, _c.value),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.45);
    final reach = size.longestSide * 0.75;
    final fade = t < 0.7 ? 1.0 : (1 - t) / 0.3;
    final paint = Paint();
    for (final p in pieces) {
      // قذف للأعلى ثم جاذبية للأسفل.
      final d = p.speed * reach * t;
      final x = origin.dx + cos(p.angle) * d;
      final y = origin.dy + sin(p.angle) * d + 0.9 * reach * t * t;
      paint.color = p.color.withValues(alpha: fade.clamp(0, 1).toDouble());
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: Offset.zero, width: p.size, height: p.size * 0.5),
                const Radius.circular(2)),
            paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// يظهر ما بداخله بنطّة لطيفة (تكبير مع ارتداد) بعد تأخير اختياري.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return child;
    final total = 450 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, v, c) {
        final local = ((v * total - delayMs) / 450).clamp(0.0, 1.0);
        final s = Curves.elasticOut.transform(local);
        return Opacity(
          opacity: local.clamp(0, 1).toDouble(),
          child: Transform.scale(scale: 0.3 + 0.7 * s, child: c),
        );
      },
      child: child,
    );
  }
}

/// تنكمش البطاقة قليلًا تحت الإصبع ثم ترتد: إحساس لمس حقيقي.
/// لا تعترض الضغطة نفسها؛ ما بداخلها يستقبلها كالمعتاد.
class Bouncy extends StatefulWidget {
  const Bouncy({super.key, required this.child});

  final Widget child;

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// أوضاع الفانوس: يلوّح (الافتراضي)، يحتفل، ينام، يفكّر.
enum MascotPose {
  wave('assets/brand/mascot.png', 'assets/brand/mascot_blink.png'),
  cheer('assets/brand/mascot_cheer.png'),
  sleep('assets/brand/mascot_sleep.png'),
  think('assets/brand/mascot_think.png'),
  explain('assets/brand/mascot_explain.png',
      'assets/brand/mascot_explain_blink.png'),
  point('assets/brand/mascot_point.png', 'assets/brand/mascot_point_blink.png'),
  clap('assets/brand/mascot_clap.png');

  const MascotPose(this.asset, [this.blink]);
  final String asset;

  /// نفس الوضع بعينين مقفولين (لو موجود) عشان الرمشة.
  final String? blink;
}

/// الفانوس: الشخصية المرافقة في براق. يطفو بهدوء، ويرمش كل كام ثانية،
/// وينطّ نطّة فرحانة لما وضعه يتغيّر أو لما الطفل يلمسه.
class Mascot extends StatefulWidget {
  const Mascot({
    super.key,
    this.size = 160,
    this.pose = MascotPose.wave,
    this.light = 0,
    this.interactive = false,
    this.onTap,
  });

  final double size;
  final MascotPose pose;

  /// نوره حوله، من 0 إلى 1، لما يقف على سماء الليل: يداه بلونها، ولا تُريان بلا
  /// نور خلفهما. لا يأخذ مكانًا.
  final double light;

  /// لو true: لمسة الطفل بتخليه ينطّ ويضحك.
  final bool interactive;

  /// يُنادى عند لمس الفانوس (مع [interactive]).
  final VoidCallback? onTap;

  /// يُطفأ في الاختبارات (test/flutter_test_config.dart) لأن الحركة لا تنتهي.
  static bool animate = true;

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800));
  late final AnimationController _hop = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));
  final _rand = Random();
  Timer? _blinkTimer;
  bool _blinking = false;
  bool _live = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _live = Mascot.animate && !reduce;
    if (_live && !_float.isAnimating) {
      _float.repeat(reverse: true);
      _scheduleBlink();
    }
    final b = widget.pose.blink;
    if (_live && b != null) precacheImage(AssetImage(b), context);
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    if (_live && old.pose != widget.pose) {
      _hop.forward(from: 0);
      final b = widget.pose.blink;
      if (b != null) precacheImage(AssetImage(b), context);
    }
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    _blinkTimer =
        Timer(Duration(milliseconds: 2200 + _rand.nextInt(3200)), () async {
      if (!mounted) return;
      if (widget.pose.blink != null) {
        setState(() => _blinking = true);
        await Future<void>.delayed(const Duration(milliseconds: 140));
        if (!mounted) return;
        setState(() => _blinking = false);
      }
      _scheduleBlink();
    });
  }

  void _tapped() {
    widget.onTap?.call();
    if (!_live) return;
    Sfx.play(SfxSound.tap);
    _hop.forward(from: 0);
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _float.dispose();
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset = _blinking && widget.pose.blink != null
        ? widget.pose.blink!
        : widget.pose.asset;
    final img = Image.asset(asset,
        key: const Key('mascot'),
        width: widget.size,
        height: widget.size,
        gaplessPlayback: true,
        semanticLabel: 'فانوس براق');
    final lit = widget.light == 0
        ? img
        : CustomPaint(painter: _LanternLight(widget.light), child: img);
    // الطفو شغّال طول الوقت: حدود رسم خاصة بيه، فكل إطار يعيد رسم الفانوس بس
    // مش الشاشة اللي حواليه.
    final body = RepaintBoundary(
        child: AnimatedBuilder(
      animation: Listenable.merge([_float, _hop]),
      builder: (_, child) {
        final f = Curves.easeInOut.transform(_float.value);
        // النطّة: يتكمّش شوية، يطير لفوق، وينزل يتمطّ ويرجع.
        final h = _hop.value;
        final up = sin(pi * h) * widget.size * 0.16;
        final squash = h == 0 ? 0.0 : sin(pi * 2 * h) * 0.08;
        return Transform.translate(
          offset: Offset(0, -6 * f - up),
          child: Transform.scale(
            scaleX: 1 + squash,
            scaleY: 1 - squash,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        );
      },
      child: lit,
    ));
    if (!widget.interactive) return body;
    return Semantics(
      button: true,
      label: 'فانوس براق',
      excludeSemantics: true,
      onTap: _tapped,
      child: GestureDetector(
        key: const Key('mascot_tap'),
        behavior: HitTestBehavior.opaque,
        onTap: _tapped,
        child: body,
      ),
    );
  }
}

/// نور الفانوس: يتجاوز صورته قليلًا، ويخفت حتى طرفه.
class _LanternLight extends CustomPainter {
  const _LanternLight(this.light);
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.width * 0.57;
    canvas.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            for (final a in const [0.7, 0.4, 0.0])
              const Color(0xFFFFD98A).withValues(alpha: a * light),
          ], stops: const [
            0,
            0.55,
            1
          ]).createShader(Rect.fromCircle(center: o, radius: r)));
  }

  @override
  bool shouldRepaint(_LanternLight old) => old.light != light;
}

/// فترات اليوم حسب ساعة الجهاز: الفانوس يستقبل الطفل الصبح بشكل وبالليل بشكل.
enum DayPart {
  morning('☀️', 'صباح الخير! يوم جديد ومغامرة جديدة'),
  noon('🌤️', 'نهارك سعيد! هيا إلى حصة اليوم'),
  evening('🌇', 'مساء الخير! نكمل رحلتنا؟'),
  night('🌙', 'ليلة سعيدة! حصة قصيرة ثم نوم هادئ');

  const DayPart(this.emoji, this.line);
  final String emoji;
  final String line;

  static DayPart of(DateTime t) {
    final h = t.hour;
    if (h >= 4 && h < 12) return morning;
    if (h >= 12 && h < 17) return noon;
    if (h >= 17 && h < 20) return evening;
    return night;
  }

  /// الساعة المستخدمة (تُثبَّت في الاختبارات).
  static DateTime Function() clock = DateTime.now;
  static DayPart get now => of(clock());

  /// حلّ المساء: يهدأ التطبيق، ويقترح ما قبل النوم.
  bool get dark => this == evening || this == night;

  /// نور الفانوس على سمائها ([Mascot.light]): يُضاء مع الغروب.
  double get lantern => switch (this) {
        evening => 0.5,
        night => 0.8,
        _ => 0,
      };
}

/// فانوس الاستقبال في الرئيسية: يلوّح الصبح، ويشاور على حصة اليوم الظهر،
/// ويحكي بالمساء، وينام بالليل. لو لمسه الطفل بالليل يصحى ويلوّح له شوية.
class GreetingMascot extends StatefulWidget {
  const GreetingMascot({super.key, this.size = 100, required this.part});

  final double size;
  final DayPart part;

  @override
  State<GreetingMascot> createState() => _GreetingMascotState();
}

class _GreetingMascotState extends State<GreetingMascot> {
  bool _awake = false;
  Timer? _sleepAgain;

  void _tapped() {
    if (widget.part != DayPart.night) return;
    setState(() => _awake = true);
    _sleepAgain?.cancel();
    if (!Mascot.animate) return;
    _sleepAgain = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _awake = false);
    });
  }

  @override
  void dispose() {
    _sleepAgain?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pose = switch (widget.part) {
      DayPart.morning => MascotPose.wave,
      DayPart.noon => MascotPose.point,
      DayPart.evening => MascotPose.explain,
      DayPart.night => _awake ? MascotPose.wave : MascotPose.sleep,
    };
    return Mascot(
        size: widget.size,
        pose: pose,
        light: widget.part.lantern,
        interactive: true,
        onTap: _tapped);
  }
}

/// سطر تحية حسب وقت اليوم (☀️ الصبح، 🌙 بالليل) تحت اسم الطفل.
class DayGreetingLine extends StatelessWidget {
  const DayGreetingLine({super.key, this.color = AppColors.cream});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = DayPart.now;
    return Row(
      children: [
        EmojiOrText(p.emoji, size: 16),
        const SizedBox(width: 6),
        Flexible(
          child: Text(p.line,
              key: const Key('day_greeting'),
              style: TextStyle(
                  color: color.withValues(alpha: 0.82),
                  fontSize: 15,
                  fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
