import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'tactile.dart';

/// شاشاتنا مصممة لعرض هاتف. على التابلت تُرسم الواجهة كلها بعرض [maxWidth]
/// ثم تُكبَّر لتملأ الشاشة، فتكبر الحروف والصور والأزرار معًا بدل أن تتمدد
/// البلاطات وحدها. وحين لا يكفي الارتفاع للتكبير (التابلت بالعرض) تبقى
/// الواجهة عمودًا في المنتصف وعلى جانبيه سماء براق.
///
/// شجرة الودجت واحدة لكل المقاسات، فلا تضيع حالة الشاشة المفتوحة عند تدوير
/// التابلت أو فتح الهاتف القابل للطي.
class PhoneWidth extends StatelessWidget {
  const PhoneWidth({super.key, required this.child, this.maxWidth = 600});

  final Widget child;
  final double maxWidth;

  /// زيادة في العرض تتمدد إليها الواجهة نفسها، بلا تكبير ولا جوانب.
  static const _slack = 40.0;

  /// أقل ارتفاع تُرسم به الواجهة، حتى لا يأكل التكبير طول الشاشة.
  static const _minHeight = 760.0;

  /// على التابلت الكبير جدًا يكفي هذا التكبير.
  static const _maxScale = 1.6;

  /// كم تُكبَّر الواجهة على شاشة بهذا المقاس، والعرض الذي تُرسم به.
  static ({double scale, double width}) fit(Size screen,
      {double maxWidth = 600}) {
    if (screen.width <= maxWidth + _slack) {
      return (scale: 1, width: screen.width);
    }
    final scale = min(screen.width / maxWidth, screen.height / _minHeight)
        .clamp(1.0, _maxScale);
    final width = screen.width / scale;
    return (scale: scale, width: width <= maxWidth + _slack ? width : maxWidth);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final (:scale, :width) = fit(mq.size, maxWidth: maxWidth);
    final side = (mq.size.width - width * scale) / 2;
    final wide = side >= 1;
    // حواف النظام (الشريط العلوي، الكيبورد…) بمقاس الواجهة قبل التكبير،
    // وما وقع منها على الجانبين لا يمس العمود.
    EdgeInsets inside(EdgeInsets e) => EdgeInsets.fromLTRB(
          max(0, e.left - side) / scale,
          e.top / scale,
          max(0, e.right - side) / scale,
          e.bottom / scale,
        );
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: wide ? _StarrySides(side) : null),
          ),
        ),
        Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                if (wide)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 28,
                  ),
              ],
            ),
            child: SizedBox(
              width: width * scale,
              height: mq.size.height,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: width,
                  height: mq.size.height / scale,
                  child: MediaQuery(
                    data: mq.copyWith(
                      size: Size(width, mq.size.height / scale),
                      devicePixelRatio: mq.devicePixelRatio * scale,
                      padding: inside(mq.padding),
                      viewPadding: inside(mq.viewPadding),
                      viewInsets: inside(mq.viewInsets),
                      systemGestureInsets: inside(mq.systemGestureInsets),
                      // مواضع الطيّ والكاميرا بمقاس الشاشة لا بمقاس العمود.
                      displayFeatures: scale == 1 && !wide ? null : const [],
                    ),
                    child: ClipRect(
                      clipBehavior: wide ? Clip.hardEdge : Clip.none,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// جانبا الشاشة على التابلت بالعرض: سماء ليل بنجوم وهلال، وتحتها ظل قباب
/// ومآذن. رسم ثابت بلا حركة حتى لا يشغل الطفل عن الدرس.
class _StarrySides extends CustomPainter {
  const _StarrySides(this.side);

  /// عرض كل جانب.
  final double side;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..shader = NightSky.gradient.createShader(all));
    const NightSkyPainter(0.2).paint(canvas, size);
    if (side < 60) return;
    _crescent(canvas, Offset(side * 0.42, size.height * 0.2),
        (side * 0.13).clamp(12.0, 40.0));
    // الجانبان صورتان متقابلتان.
    for (final right in [false, true]) {
      canvas.save();
      if (right) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      canvas.clipRect(Rect.fromLTWH(0, 0, side, size.height));
      _skyline(canvas, size.height);
      canvas.restore();
    }
  }

  /// هلال أول الشهر: المضيء منه أسفل اليمين.
  void _crescent(Canvas c, Offset o, double r) {
    final moon = Path()..addOval(Rect.fromCircle(center: o, radius: r));
    final bite = Path()
      ..addOval(Rect.fromCircle(
          center: o.translate(-r * 0.42, -r * 0.18), radius: r * 0.86));
    c.drawPath(Path.combine(PathOperation.difference, moon, bite),
        Paint()..color = AppColors.gold.withValues(alpha: 0.85));
  }

  /// قبة بين مئذنتين على تلّ، بعرض الجانب كله.
  void _skyline(Canvas c, double bottom) {
    final u = side / 100;
    final far = Paint()..color = const Color(0xFF16214A);
    final near = Paint()..color = const Color(0xFF1D2B5C);
    final light = Paint()..color = AppColors.gold.withValues(alpha: 0.55);
    final ground = bottom - 13 * u;

    void minaret(double x, double h, Paint p) {
      final top = ground - h * u;
      c.drawRect(
          Rect.fromLTRB((x - 3) * u, top, (x + 3) * u, bottom), p); // البدن
      c.drawRect(
          Rect.fromLTRB(
              (x - 4.6) * u, top + 9 * u, (x + 4.6) * u, top + 11 * u),
          p); // الشرفة
      c.drawPath(
          Path()
            ..moveTo((x - 3.4) * u, top)
            ..quadraticBezierTo((x - 3) * u, top - 5 * u, x * u, top - 9 * u)
            ..quadraticBezierTo((x + 3) * u, top - 5 * u, (x + 3.4) * u, top)
            ..close(),
          p); // الرأس
      c.drawCircle(Offset(x * u, top + 5 * u), 0.9 * u, light);
    }

    minaret(14, 40, far);
    minaret(86, 32, far);
    // المبنى والقبة.
    c.drawRect(Rect.fromLTRB(24 * u, ground - 16 * u, 76 * u, bottom), near);
    c.drawPath(
        Path()
          ..moveTo(33 * u, ground - 16 * u)
          ..cubicTo(28 * u, ground - 32 * u, 44 * u, ground - 37 * u, 50 * u,
              ground - 44 * u)
          ..cubicTo(56 * u, ground - 37 * u, 72 * u, ground - 32 * u, 67 * u,
              ground - 16 * u)
          ..close(),
        near);
    for (final x in [33.0, 44.3, 55.7, 67.0]) {
      c.drawRRect(
          RRect.fromRectAndCorners(
              Rect.fromCenter(
                  center: Offset(x * u, ground - 6.5 * u),
                  width: 4.4 * u,
                  height: 8 * u),
              topLeft: Radius.circular(2.2 * u),
              topRight: Radius.circular(2.2 * u)),
          light);
    }
    // التلّ.
    c.drawPath(
        Path()
          ..moveTo(0, bottom)
          ..lineTo(0, ground + 3 * u)
          ..quadraticBezierTo(50 * u, ground - 5 * u, 100 * u, ground + 4 * u)
          ..lineTo(100 * u, bottom)
          ..close(),
        Paint()..color = const Color(0xFF0B1228));
  }

  @override
  bool shouldRepaint(_StarrySides old) => old.side != side;
}

/// الهاتف يبقى بالطول: الأطفال يميلونه كثيرًا، وبالعرض تصغر الألعاب ويختفي
/// نص القصة تحت رسمتها. والتابلت يدور كما يشاء، و[PhoneWidth] تلائمه.
class PortraitPhones extends StatefulWidget {
  const PortraitPhones({super.key, required this.child});

  final Widget child;

  /// هل تُثبَّت شاشة أقصر ضلعيها [short]؟ التابلت من 600 (حدّ أندرويد نفسه)
  /// والهاتف دون 500. وما بينهما يبقى على حاله [now]: شريط النظام ينقص ارتفاع
  /// التابلت الصغير بالعرض، ولو كان الحدّ واحدًا لظلّ يدور ذهابًا وإيابًا.
  static bool locks(double short, {required bool now}) =>
      short < 500 || (now && short < 600);

  @override
  State<PortraitPhones> createState() => _PortraitPhonesState();
}

class _PortraitPhonesState extends State<PortraitPhones> {
  bool? _locked;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final short = MediaQuery.sizeOf(context).shortestSide;
    if (short == 0) return; // أول إطار قبل أن يصل مقاس الشاشة
    final lock = PortraitPhones.locks(short, now: _locked ?? false);
    if (lock == _locked) return;
    _locked = lock;
    SystemChrome.setPreferredOrientations(
        lock ? const [DeviceOrientation.portraitUp] : DeviceOrientation.values);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
