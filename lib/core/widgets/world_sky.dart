import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'celebration.dart';
import 'phone_bars.dart';
import 'tactile.dart';

/// سماء الرئيسية تعيش مع يوم الطفل، مثل الفانوس: صبح فاتح بشمس وسحاب،
/// ظهر أزرق صافٍ، مغرب برتقالي بأول النجوم، وليل كحلي بنجومه (هوية براق).
class WorldSky extends StatefulWidget {
  const WorldSky({super.key, required this.child, this.part, this.sunX});

  final Widget child;

  /// فترة ثابتة (للمعاينة)؛ وإلا فحسب ساعة الجهاز.
  final DayPart? part;

  /// موضع الشمس أفقيًا (نسبة من العرض) للشاشات التي في وسط أعلاها عنوان،
  /// حتى لا يقع العنوان فوق الشمس. بدونها فمكان الرئيسية المعتاد.
  final double? sunX;

  /// يُطفأ في الاختبارات لأن حركة السحاب لا تنتهي.
  static bool animate = true;

  /// سماء داكنة (مغرب وليل): النص فوقها فاتح.
  static bool isDark(DayPart p) => p == DayPart.evening || p == DayPart.night;

  /// لون النص فوق السماء مباشرة.
  static Color ink(DayPart p) => isDark(p) ? AppColors.cream : AppColors.navy;

  /// لون السطر الصغير فوق اسم الطفل («السلام عليكم»).
  static Color accent(DayPart p) => switch (p) {
        // المغرب أفتح من الليل: ذهبي أفتح، فلا يبهت على سحابه.
        DayPart.evening => const Color(0xFFF3CF92),
        DayPart.night => AppColors.gold,
        _ => const Color(0xFF6B3A0E),
      };

  /// مليان شريط التقدّم على بطاقات هذا الوقت، وفارغه.
  static Color fill(DayPart p) => isDark(p) ? accent(p) : AppColors.deepGold;
  static Color track(DayPart p) =>
      isDark(p) ? AppColors.trackOnDark : AppColors.track;

  /// بطاقة شفافة على السماء: تظهر السماء من خلالها، ويُقرأ ما فيها حيثما وصلت.
  static Color glass(DayPart p) => switch (p) {
        // أسفل سماء المغرب فاتح: بنفسجي من أعلاها يُظلّل البطاقة.
        DayPart.evening => const Color(0x99241A57),
        DayPart.night => Colors.white.withValues(alpha: 0.07),
        _ => Colors.white.withValues(alpha: 0.88),
      };

  /// لون أساس الشاشة تحت السماء (يظهر خلف شريط التبويب عند السحب).
  static Color base(DayPart p) => switch (p) {
        DayPart.morning => const Color(0xFFFFF1DA),
        DayPart.noon => const Color(0xFFE6F5FF),
        DayPart.evening => const Color(0xFF3A2D6B),
        DayPart.night => AppColors.navy,
      };

  @override
  State<WorldSky> createState() => _WorldSkyState();
}

class _WorldSkyState extends State<WorldSky>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 90));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (WorldSky.animate && !reduce && !_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.part ?? DayPart.now;
    final top = PhoneBars.of(context).top;
    // ما فوق السماء آخر الطبقات دائمًا، فلا يُبنى من أوله حين يحلّ الليل.
    return PhoneBars(
        on: WorldSky.base(p),
        child: Stack(
          children: [
            if (p == DayPart.night)
              const Positioned.fill(child: NightStars())
            else ...[
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: _gradient(p),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => CustomPaint(
                        painter: _DaySkyPainter(p, _c.value, widget.sunX, top)),
                  ),
                ),
              ),
            ],
            widget.child,
          ],
        ));
  }

  static List<Color> _gradient(DayPart p) => switch (p) {
        DayPart.morning => const [
            Color(0xFF86CDF2),
            Color(0xFFC4E9FA),
            Color(0xFFFFF1DA),
          ],
        DayPart.noon => const [
            Color(0xFF4FAEEB),
            Color(0xFF9DD8F7),
            Color(0xFFE6F5FF),
          ],
        // تُمرَّر الصفحة فوقها: لا يفتح أسفلها عن حدّ يُقرأ عليه الكلام الفاتح.
        _ => const [
            Color(0xFF26285F),
            Color(0xFF5E4592),
            Color(0xFFB3557F),
            Color(0xFFCF6A4F),
            Color(0xFFD4703F),
          ],
      };
}

class _DaySkyPainter extends CustomPainter {
  _DaySkyPainter(this.part, this.t, this.sunX, this.top);

  final DayPart part;
  final double? sunX;

  /// ما يأخذه شريط الهاتف من أعلى الشاشة.
  final double top;

  /// موضع السحاب في دورته (0..1).
  final double t;

  static final _clouds = () {
    final r = Random(7);
    return [
      // (x0, y, حجم، سرعة)
      for (var i = 0; i < 5; i++)
        (
          r.nextDouble(),
          0.03 + i * 0.055 + r.nextDouble() * 0.03,
          0.7 + r.nextDouble() * 0.6,
          i.isEven ? 1.0 : 2.0,
        )
    ];
  }();

  static final _stars = () {
    final r = Random(3);
    return [
      for (var i = 0; i < 18; i++)
        (r.nextDouble(), r.nextDouble() * 0.28, 0.5 + r.nextDouble() * 0.9)
    ];
  }();

  bool get _evening => part == DayPart.evening;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    if (_evening) {
      final p = Paint();
      for (final (x, y, s) in _stars) {
        p.color = Colors.white.withValues(alpha: 0.55);
        paintStar(canvas, Offset(x * w, y * size.height), s, p);
      }
      // بين القفل والشعار أعلى الرئيسية، فلا يقف خلف الفانوس ولا خلف كلام.
      _crescent(canvas, Offset(w * (sunX ?? 0.34), top + 36), 17);
    } else {
      _sun(
          canvas,
          sunX != null
              ? Offset(w * sunX!, top + 30)
              : part == DayPart.morning
                  ? Offset(w * 0.42, 34)
                  : Offset(w * 0.55, 14));
    }
    final cloud = Paint()
      ..color = _evening
          ? const Color(0xFFF7B9C9).withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.85);
    for (final (x0, y, s, speed) in _clouds) {
      final span = w + 220;
      final x = ((x0 + t * speed) % 1.0) * span - 110;
      _cloud(canvas, Offset(x, y * size.height + 40), 34 * s, cloud);
    }
  }

  void _sun(Canvas c, Offset o) {
    c.drawCircle(
      o,
      120,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFE9A8).withValues(alpha: 0.85),
          const Color(0xFFFFE9A8).withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: o, radius: 120)),
    );
    c.drawCircle(o, 34, Paint()..color = const Color(0xFFFFD45C));
    c.drawCircle(
        o.translate(-8, -9), 12, Paint()..color = const Color(0xFFFFE89A));
  }

  /// هلال أول الشهر كما يُرى بعد المغرب: المضيء منه جهة الشمس (أسفل اليمين).
  void _crescent(Canvas c, Offset o, double r) {
    final moon = Path()..addOval(Rect.fromCircle(center: o, radius: r));
    final bite = Path()
      ..addOval(Rect.fromCircle(
          center: o.translate(-r * 0.45, -r * 0.2), radius: r * 0.9));
    c.drawPath(Path.combine(PathOperation.difference, moon, bite),
        Paint()..color = const Color(0xFFFFE3A3));
  }

  /// شكل واحد: لو رُسمت أجزاؤها وحدها لظهر تداخلها، لأنها شفافة.
  void _cloud(Canvas c, Offset o, double r, Paint p) => c.drawPath(
      Path()
        ..addOval(Rect.fromCircle(center: o, radius: r))
        ..addOval(Rect.fromCircle(
            center: o.translate(r * 0.9, r * 0.25), radius: r * 0.75))
        ..addOval(Rect.fromCircle(
            center: o.translate(-r * 0.9, r * 0.3), radius: r * 0.65))
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(o.dx - r * 1.5, o.dy + r * 0.1, r * 3.1, r * 0.85),
            Radius.circular(r * 0.45))),
      p);

  @override
  bool shouldRepaint(_DaySkyPainter old) =>
      old.t != t || old.part != part || old.sunX != sunX || old.top != top;
}
