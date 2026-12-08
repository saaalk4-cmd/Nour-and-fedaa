import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// لون كل قسم في الدروس: الخلفية بتاخد درجة فاتحة منه، فكل قسم له إحساسه.
Color sectionAccent(String? section) {
  final s = (section ?? '').replaceFirst('t_', '');
  return switch (s) {
    'quran' || 'listen' => AppColors.teal,
    'arabic' || 'letters' => const Color(0xFFF29E38),
    'akhlaq' || 'adab' => AppColors.rose,
    'prayer' || 'salah' => const Color(0xFF4A90D9),
    'adhkar' => const Color(0xFF8E6FD8),
    'aqeedah' || 'know' => const Color(0xFF3FA796),
    'ramadan' => const Color(0xFF7C5CC4),
    _ => AppColors.leaf,
  };
}

/// خلفية الدرس: تدرّج هادي من لون القسم للكريمي، وفقاعات ونجوم خفيفة ثابتة.
class LessonBackdrop extends StatelessWidget {
  const LessonBackdrop({super.key, this.section, required this.child});

  final String? section;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = sectionAccent(section);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(AppColors.cream, c, 0.22)!,
            AppColors.cream,
            Color.lerp(AppColors.cream, c, 0.10)!,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: CustomPaint(
        painter: _BubblesPainter(c, section.hashCode),
        child: child,
      ),
    );
  }
}

class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.color, this.seed);

  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(seed);
    final fill = Paint()..color = color.withValues(alpha: 0.10);
    for (var i = 0; i < 7; i++) {
      final x = r.nextDouble() * size.width;
      final y = r.nextDouble() * size.height;
      canvas.drawCircle(Offset(x, y), 30 + r.nextDouble() * 70, fill);
    }
    final star = Paint()..color = AppColors.gold.withValues(alpha: 0.35);
    for (var i = 0; i < 10; i++) {
      final p =
          Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      _sparkle(canvas, p, 4 + r.nextDouble() * 5, star);
    }
  }

  static void _sparkle(Canvas c, Offset p, double s, Paint paint) {
    final path = Path()
      ..moveTo(p.dx, p.dy - s)
      ..quadraticBezierTo(p.dx, p.dy, p.dx + s, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + s)
      ..quadraticBezierTo(p.dx, p.dy, p.dx - s, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - s);
    c.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BubblesPainter old) =>
      old.color != color || old.seed != seed;
}

/// انتقال بين خطوات الدرس: الجديدة تدخل من ناحية «قدّام» وتظهر، والقديمة تختفي.
class StepTransition extends StatelessWidget {
  const StepTransition({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  /// يُطفأ في الاختبارات عشان ما يبقاش فيه خطوتين ظاهرين مع بعض.
  static bool animate = true;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!animate || reduce) return child;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (cur, prev) => Stack(
        alignment: Alignment.topCenter,
        children: [...prev, if (cur != null) cur],
      ),
      transitionBuilder: (child, a) {
        final entering = child.key == ValueKey(index);
        // في RTL «قدّام» ناحية الشمال.
        final dir =
            Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
        final slide = Tween<Offset>(
          begin: Offset(entering ? -0.25 * dir : 0.25 * dir, 0),
          end: Offset.zero,
        ).animate(a);
        return FadeTransition(
          opacity: a,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: KeyedSubtree(key: ValueKey(index), child: child),
    );
  }
}

/// نجوم صغيرة بتطلع من حوالين الإجابة الصح مرة واحدة.
class SparkleBurst extends StatefulWidget {
  const SparkleBurst({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<SparkleBurst> createState() => _SparkleBurstState();
}

class _SparkleBurstState extends State<SparkleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 750));

  @override
  void didUpdateWidget(SparkleBurst old) {
    super.didUpdateWidget(old);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.active && !old.active && StepTransition.animate && !reduce) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value;
          final scale = _c.isAnimating
              ? 1 + 0.12 * sin(pi * Curves.easeOut.transform(t))
              : 1.0;
          return CustomPaint(
            foregroundPainter: _c.isAnimating ? _SparklePainter(t) : null,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: widget.child,
      );
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = size.shortestSide * 0.45 + 40 * Curves.easeOut.transform(t);
    final paint = Paint()
      ..color = AppColors.gold.withValues(alpha: (1 - t).clamp(0, 1));
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4 + 0.3;
      final p = center + Offset(cos(a), sin(a)) * reach;
      _BubblesPainter._sparkle(canvas, p, 9 * (1 - t * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.t != t;
}
