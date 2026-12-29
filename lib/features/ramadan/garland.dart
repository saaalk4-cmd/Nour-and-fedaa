import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/tactile.dart';
import '../hifz/lantern.dart';

/// زينة رمضان: حبل من طرف الشاشة إلى طرفها، عليه أعلام ملوّنة وفوانيس، وتحته نجوم.
class Garland extends StatelessWidget {
  const Garland({super.key, this.height = 58});

  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(double.infinity, height),
        painter: const _GarlandPainter(),
      );
}

class _GarlandPainter extends CustomPainter {
  const _GarlandPainter();

  static const _flags = [
    AppColors.gold,
    AppColors.terracotta,
    Color(0xFF3FB5A3),
    Color(0xFFF1E3C4),
    Color(0xFF9F86E6),
  ];

  /// (موضعها من عرض الزينة، ومن ارتفاعها، وحجمها)
  static const _stars = [
    (0.05, 0.86, 1.5),
    (0.14, 0.66, 0.9),
    (0.25, 0.95, 1.1),
    (0.43, 0.8, 1.7),
    (0.57, 0.97, 0.9),
    (0.76, 0.85, 1.3),
    (0.88, 0.7, 0.9),
    (0.95, 0.95, 1.6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, s) in _stars) {
      paintStar(canvas, Offset(x * size.width, y * size.height), s,
          Paint()..color = Colors.white.withValues(alpha: 0.3 + 0.28 * s));
    }

    // على شاشة أعرض يزيد عدد الأقواس، ولا يطول القوس.
    final arcs = max(3, (size.width / 130).round());
    const top = 3.0, sag = 15.0, flags = 6;
    final w = size.width / arcs;
    Offset on(int arc, double t) =>
        Offset((arc + t) * w, top + sag * 4 * t * (1 - t));

    final rope = Path()..moveTo(0, top);
    for (var arc = 0; arc < arcs; arc++) {
      rope.quadraticBezierTo(
          (arc + 0.5) * w, top + sag * 2, (arc + 1) * w, top);
      for (var i = 0; i < flags; i++) {
        final a = on(arc, (i + 0.2) / flags), b = on(arc, (i + 0.8) / flags);
        final along = b - a, middle = Offset.lerp(a, b, 0.5)!;
        final tip = middle + Offset(-along.dy, along.dx) / along.distance * 13;
        canvas.drawPath(Path()..addPolygon([a, b, tip], true),
            Paint()..color = _flags[(arc * flags + i) % _flags.length]);
      }
    }
    canvas.drawPath(
        rope,
        Paint()
          ..color = const Color(0xFFE7C88C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);

    // بين كل قوسين فانوس.
    const lantern = Size(25, 25 * SurahLantern.ratio);
    for (var arc = 1; arc < arcs; arc++) {
      canvas
        ..save()
        ..translate(arc * w - lantern.width / 2, top);
      const LanternPainter(glow: 1).paint(canvas, lantern);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) => false;
}
