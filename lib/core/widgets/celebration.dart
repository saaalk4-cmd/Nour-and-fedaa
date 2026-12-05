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

/// شريط تقدّم يمتلئ بحركة عند ظهوره أو تغيّره.
class AnimatedBar extends StatelessWidget {
  const AnimatedBar({
    super.key,
    required this.value,
    this.minHeight = 8,
    this.color = AppColors.gold,
    this.background = const Color(0xFFEBDDBE),
  });

  final double value;
  final double minHeight;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => ClipRRect(
          borderRadius: BorderRadius.circular(minHeight),
          child: LinearProgressIndicator(
            value: v,
            minHeight: minHeight,
            backgroundColor: background,
            color: color,
          ),
        ),
      );
}

/// أوضاع الفانوس: يلوّح (الافتراضي)، يحتفل، ينام، يفكّر.
enum MascotPose {
  wave('assets/brand/mascot.png'),
  cheer('assets/brand/mascot_cheer.png'),
  sleep('assets/brand/mascot_sleep.png'),
  think('assets/brand/mascot_think.png'),
  explain('assets/brand/mascot_explain.png'),
  point('assets/brand/mascot_point.png'),
  clap('assets/brand/mascot_clap.png');

  const MascotPose(this.asset);
  final String asset;
}

/// الفانوس: الشخصية المرافقة في براق. يطفو بهدوء صعودًا وهبوطًا.
class Mascot extends StatefulWidget {
  const Mascot({super.key, this.size = 160, this.pose = MascotPose.wave});

  final double size;
  final MascotPose pose;

  /// يُطفأ في الاختبارات (test/flutter_test_config.dart) لأن الحركة لا تنتهي.
  static bool animate = true;

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (Mascot.animate && !reduce && !_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(widget.pose.asset,
        key: const Key('mascot'),
        width: widget.size,
        height: widget.size,
        semanticLabel: 'فانوس براق');
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -6 * Curves.easeInOut.transform(_c.value)),
        child: child,
      ),
      child: img,
    );
  }
}
