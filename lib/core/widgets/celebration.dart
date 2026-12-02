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
