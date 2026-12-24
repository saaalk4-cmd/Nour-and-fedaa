import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// قمر «ركن الاستماع»: بدر بفوّهاته، وحوله هالة، وحلقة فيها ما سُمع.
class MoonPainter extends CustomPainter {
  const MoonPainter({this.heard});

  /// ما سُمع من 0 إلى 1 (null = بلا حلقة).
  final double? heard;

  /// موضع كل فوّهة من مركز القمر، ونصف قطرها. ووسطه خالٍ لزر التشغيل.
  static const _craters = [
    (-0.56, -0.42, 0.15),
    (0.12, -0.76, 0.09),
    (0.58, -0.46, 0.11),
    (0.68, 0.24, 0.16),
    (0.20, 0.72, 0.10),
    (-0.38, 0.62, 0.15),
    (-0.76, 0.14, 0.09),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final all = size.shortestSide / 2;
    final r = heard == null ? all : all * 0.82;
    Paint light(double radius, Alignment from, List<Color> colors,
            [List<double>? stops]) =>
        Paint()
          ..shader = RadialGradient(center: from, colors: colors, stops: stops)
              .createShader(Rect.fromCircle(center: o, radius: radius));

    canvas
      ..drawCircle(
          o,
          r * 1.55,
          light(r * 1.55, Alignment.center, const [
            Color(0x80FFE3A0),
            Color(0x2EFFD98A),
            Color(0x00FFD98A),
          ], const [
            0.55,
            0.78,
            1
          ]))
      ..drawCircle(
          o,
          r,
          light(r * 1.25, const Alignment(-0.35, -0.4), const [
            Color(0xFFFFFDF2),
            Color(0xFFFBEBC0),
            Color(0xFFDDB46C),
          ], const [
            0,
            0.5,
            1
          ]));
    for (final (x, y, c) in _craters) {
      final at = o + Offset(x, y) * r;
      canvas
        ..drawCircle(at.translate(r * 0.012, r * 0.016), c * r,
            Paint()..color = const Color(0x99FFF7DD))
        ..drawCircle(at, c * r, Paint()..color = const Color(0x59CF9F52));
    }

    if (heard case final part?) {
      final ring = Rect.fromCircle(center: o, radius: all * 0.94);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = all * 0.055;
      canvas.drawArc(ring, 0, 2 * pi, false,
          line..color = Colors.white.withValues(alpha: 0.16));
      if (part > 0) {
        canvas.drawArc(
            ring, -pi / 2, 2 * pi * part, false, line..color = AppColors.gold);
      }
    }
  }

  @override
  bool shouldRepaint(MoonPainter old) => old.heard != heard;
}
