import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/widgets/tactile.dart';
import '../../domain/hifz_sky.dart';

/// أخضر الختم وأشرطة الحفظ.
const hifzGreen = Color(0xFF3FB27C);

/// فانوس سورة في «سماء حفظي»: نوره بقدر [SurahLight.glow]، وعليه ختم الحفظ
/// الأخضر إن وضعه ولي الأمر، وعلامة 🔁 إن حان وقت مراجعتها. يزيد النور بحركة.
class SurahLantern extends StatelessWidget {
  const SurahLantern({
    super.key,
    required this.glow,
    this.sealed = false,
    this.due = false,
    this.width = 56,
  });

  SurahLantern.of(SurahLight l, {super.key, this.width = 56})
      : glow = l.glow,
        sealed = l.sealed,
        due = l.dueLesson != null;

  final double glow;
  final bool sealed;
  final bool due;
  final double width;

  /// نسبة الطول إلى العرض.
  static const ratio = 1.56;

  double get height => width * ratio;

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: glow),
                duration: Duration(milliseconds: calm ? 0 : 900),
                curve: Curves.easeInOut,
                builder: (_, v, __) =>
                    CustomPaint(painter: LanternPainter(glow: v)),
              ),
            ),
          ),
          if (sealed)
            PositionedDirectional(
              end: -width * 0.10,
              bottom: height * 0.03,
              child: HifzSeal(size: width * 0.46),
            ),
          if (due)
            PositionedDirectional(
              start: -width * 0.08,
              top: height * 0.18,
              child: Breathing(
                amount: 0.12,
                child: Container(
                  width: width * 0.40,
                  height: width * 0.40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF2E8B83),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Icon(Icons.replay_rounded,
                      color: Colors.white, size: width * 0.27),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ختم الحفظ: ختم أخضر بحافة ذهبية مسنّنة.
class HifzSeal extends StatelessWidget {
  const HifzSeal({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: const _SealPainter(),
      );
}

class _SealPainter extends CustomPainter {
  const _SealPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.width / 2;
    final edge = Path();
    const teeth = 12;
    for (var i = 0; i <= teeth * 8; i++) {
      final a = i / (teeth * 8) * pi * 2;
      final d = r * (0.93 + 0.07 * cos(a * teeth));
      final p = o + Offset(cos(a), sin(a)) * d;
      i == 0 ? edge.moveTo(p.dx, p.dy) : edge.lineTo(p.dx, p.dy);
    }
    edge.close();
    canvas
      ..drawPath(
          edge.shift(Offset(0, r * 0.12)),
          Paint()
            ..color = const Color(0x66000000)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12))
      ..drawPath(
          edge,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE6A6), Color(0xFFD99B3C)],
            ).createShader(Rect.fromCircle(center: o, radius: r)))
      ..drawCircle(
          o,
          r * 0.76,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF45B981), Color(0xFF1F7F55)],
            ).createShader(Rect.fromCircle(center: o, radius: r * 0.76)));
    canvas.drawPath(
        Path()
          ..moveTo(o.dx - r * 0.36, o.dy + r * 0.02)
          ..lineTo(o.dx - r * 0.09, o.dy + r * 0.30)
          ..lineTo(o.dx + r * 0.40, o.dy - r * 0.28),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.20
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_SealPainter old) => false;
}

/// رسم الفانوس: حلقة وقبة وزجاج منفوخ بضلعين وقاعدة. [glow] من 0 إلى 1.
class LanternPainter extends CustomPainter {
  const LanternPainter({required this.glow});

  final double glow;

  // مطفأ، ثم نور خافت دافئ، ثم نور كامل: ثلاث درجات تنتقل بينها الألوان، فلا
  // يمر الدفء برمادي.
  static const _metal = [
    [Color(0xFF6B77AE), Color(0xFF414C82)],
    [Color(0xFFDDB06A), Color(0xFF8F6230)],
    [Color(0xFFFBE0A0), Color(0xFFC48A38)],
  ];
  static const _glass = [
    [
      Color(0xFF232C5C),
      Color(0xFF212A58),
      Color(0xFF1C2450),
      Color(0xFF161D44)
    ],
    [
      Color(0xFFFFE3A0),
      Color(0xFFF3B45C),
      Color(0xFFA9602A),
      Color(0xFF6B3A1E)
    ],
    [
      Color(0xFFFFFBE2),
      Color(0xFFFFE08A),
      Color(0xFFFFAF3E),
      Color(0xFFE07B2A)
    ],
  ];

  /// أول يوم تدريب: هنا يكتمل الانتقال من المطفأ إلى الخافت.
  static const _first = 0.3;

  Color _tone(List<List<Color>> steps, int i) => glow <= _first
      ? Color.lerp(steps[0][i], steps[1][i], glow / _first)!
      : Color.lerp(steps[1][i], steps[2][i], (glow - _first) / (1 - _first))!;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset at(double x, double y) => Offset(x * w, y * h);
    final box = Offset.zero & size;
    final heart = at(0.5, 0.57);

    // الهالة حول الفانوس المنوّر.
    if (glow > 0) {
      final r = w * (0.75 + 0.55 * glow);
      canvas.drawCircle(
          heart,
          r,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFFFCB66).withValues(alpha: 0.62 * glow),
              const Color(0xFFFFB648).withValues(alpha: 0.22 * glow),
              const Color(0x00FFB648),
            ], stops: const [
              0.2,
              0.55,
              1
            ]).createShader(Rect.fromCircle(center: heart, radius: r)));
    }

    final metal = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [for (var i = 0; i < 2; i++) _tone(_metal, i)],
      ).createShader(box);
    final line = Paint()
      ..shader = metal.shader
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.035;

    // الحلقة والقبة.
    canvas
      ..drawCircle(
          at(0.5, 0.05),
          w * 0.062,
          Paint()
            ..shader = metal.shader
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.038)
      ..drawPath(
          Path()
            ..moveTo(0.27 * w, 0.275 * h)
            ..cubicTo(
                0.29 * w, 0.20 * h, 0.44 * w, 0.185 * h, 0.5 * w, 0.09 * h)
            ..cubicTo(
                0.56 * w, 0.185 * h, 0.71 * w, 0.20 * h, 0.73 * w, 0.275 * h)
            ..close(),
          metal);

    // الزجاج: مطفأ كحلي، والمنوّر دافئ من قلبه إلى حافته.
    final glass = Path()
      ..moveTo(0.24 * w, 0.31 * h)
      ..cubicTo(0.06 * w, 0.42 * h, 0.06 * w, 0.64 * h, 0.27 * w, 0.80 * h)
      ..lineTo(0.73 * w, 0.80 * h)
      ..cubicTo(0.94 * w, 0.64 * h, 0.94 * w, 0.42 * h, 0.76 * w, 0.31 * h)
      ..close();
    canvas.drawPath(
        glass,
        Paint()
          ..shader = RadialGradient(
            colors: [for (var i = 0; i < 4; i++) _tone(_glass, i)],
            stops: const [0, 0.32, 0.72, 1],
          ).createShader(Rect.fromCircle(center: heart, radius: h * 0.34)));

    // اللهب.
    if (glow > 0) {
      final s = 0.6 + 0.4 * glow;
      final base = at(0.5, 0.72);
      final fw = w * 0.13 * s, fh = h * 0.24 * s;
      canvas.drawPath(
          Path()
            ..moveTo(base.dx, base.dy)
            ..cubicTo(base.dx - fw * 1.5, base.dy - fh * 0.25,
                base.dx - fw * 0.5, base.dy - fh * 0.6, base.dx, base.dy - fh)
            ..cubicTo(base.dx + fw * 0.5, base.dy - fh * 0.6,
                base.dx + fw * 1.5, base.dy - fh * 0.25, base.dx, base.dy)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: 0.55 + 0.45 * glow));
    }

    // الضلعان على الزجاج، ولمعة على جانبه.
    canvas
      ..drawPath(
          Path()
            ..moveTo(0.40 * w, 0.31 * h)
            ..cubicTo(
                0.30 * w, 0.44 * h, 0.30 * w, 0.64 * h, 0.41 * w, 0.80 * h)
            ..moveTo(0.60 * w, 0.31 * h)
            ..cubicTo(
                0.70 * w, 0.44 * h, 0.70 * w, 0.64 * h, 0.59 * w, 0.80 * h),
          line)
      ..drawPath(
          Path()
            ..moveTo(0.20 * w, 0.42 * h)
            ..cubicTo(
                0.14 * w, 0.50 * h, 0.15 * w, 0.58 * h, 0.19 * w, 0.65 * h),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.16 + 0.34 * glow)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w * 0.045);

    // الطوقان والقاعدة وما يتدلى منها.
    RRect band(double l, double t, double r, double b) =>
        RRect.fromRectAndRadius(Rect.fromLTRB(l * w, t * h, r * w, b * h),
            Radius.circular(w * 0.03));
    canvas
      ..drawRRect(band(0.19, 0.268, 0.81, 0.318), metal)
      ..drawRRect(band(0.21, 0.785, 0.79, 0.835), metal)
      ..drawPath(
          Path()
            ..moveTo(0.30 * w, 0.83 * h)
            ..lineTo(0.70 * w, 0.83 * h)
            ..lineTo(0.60 * w, 0.905 * h)
            ..lineTo(0.40 * w, 0.905 * h)
            ..close(),
          metal)
      ..drawLine(at(0.5, 0.905), at(0.5, 0.95), line)
      ..drawCircle(at(0.5, 0.965), w * 0.045, metal);
  }

  @override
  bool shouldRepaint(LanternPainter old) => old.glow != glow;
}
