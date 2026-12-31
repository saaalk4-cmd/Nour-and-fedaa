import 'emoji3d.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../feedback/sfx.dart';
import '../theme/app_theme.dart';
import 'phone_bars.dart';

/// يُغمّق اللون أو يفتّحه بنسبة (سالب = أغمق).
Color shade(Color c, double amount) {
  final h = HSLColor.fromColor(c);
  return h
      .withLightness((h.lightness + amount).clamp(0.0, 1.0).toDouble())
      .toColor();
}

/// زر/بطاقة مجسّمة: سطح بتدرّج لوني فوق «حافة» أغمق تحته.
/// عند اللمس ينزل السطح على حافته كزر حقيقي، ثم يرتد.
class Tactile extends StatefulWidget {
  const Tactile({
    super.key,
    required this.child,
    required this.color,
    this.onTap,
    this.radius = 26,
    this.depth = 6,
    this.padding = const EdgeInsets.all(16),
    this.border,
    this.gradient = true,
    this.tapKey,
    this.sound = true,
  });

  final Widget child;
  final Color color;
  final VoidCallback? onTap;
  final double radius;
  final double depth;
  final EdgeInsetsGeometry padding;
  final Color? border;
  final bool gradient;

  /// مفتاح لعنصر اللمس نفسه (للاختبارات).
  final Key? tapKey;

  /// نقرة صوتية عند اللمس (تُطفأ حين يصدر صاحبها صوتًا خاصًا).
  final bool sound;

  static const borderWidth = 1.5;

  @override
  State<Tactile> createState() => _TactileState();
}

class _TactileState extends State<Tactile> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final lip = shade(c, -0.16);
    final r = BorderRadius.circular(widget.radius);
    final press = _down ? widget.depth - 1 : 0.0;
    return Semantics(
      button: widget.onTap != null,
      child: GestureDetector(
        key: widget.tapKey,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.sound) Sfx.play(SfxSound.tap);
                widget.onTap!();
              },
        child: Padding(
          padding: EdgeInsets.only(bottom: widget.depth),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // الحافة
              Positioned.fill(
                top: widget.depth,
                bottom: -widget.depth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: lip,
                    borderRadius: r,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                ),
              ),
              // السطح
              AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                transform: Matrix4.translationValues(0, press, 0),
                padding: widget.padding,
                decoration: BoxDecoration(
                  borderRadius: r,
                  color: widget.gradient ? null : c,
                  gradient: widget.gradient
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [shade(c, 0.07), c],
                        )
                      : null,
                  border: Border.all(
                      color: widget.border ?? shade(c, 0.12),
                      width: Tactile.borderWidth),
                ),
                child: widget.child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// أيقونة داخل دائرة لامعة بتدرّج: بديل أنظف من الإيموجي العاري.
class IconBubble extends StatelessWidget {
  const IconBubble({
    super.key,
    required this.child,
    required this.color,
    this.size = 56,
    this.shine = 0.18,
  });

  final Widget child;
  final Color color;
  final double size;

  /// كم يفتح اللون عند لمعته. وصفر لرقم أو حرف أبيض: كان يبهت فيها.
  final double shine;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.35, -0.45),
            radius: 0.9,
            colors: [shade(color, shine), color, shade(color, -0.1)],
            stops: const [0, 0.6, 1],
          ),
          boxShadow: [
            BoxShadow(
              color: shade(color, -0.25).withValues(alpha: 0.45),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: FittedBox(
          child: Padding(padding: EdgeInsets.all(size * 0.16), child: child),
        ),
      );
}

/// سماء الليل: تدرّج كحلي، نجوم ثابتة تتلألأ بهدوء، وزخرفة نجمة ثمانية خافتة.
class NightSky extends StatelessWidget {
  const NightSky({super.key, required this.child, this.words});

  final Widget child;

  /// انظر [NightSkyPainter.words].
  final Rect? words;

  /// يُطفأ في الاختبارات لأن التلألؤ لا ينتهي.
  static bool animate = true;

  /// تدرّج السماء، ويستعمله أيضًا جانبا الشاشة على التابلت (PhoneWidth).
  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1C2A5E), AppColors.navy, Color(0xFF0A1024)],
    stops: [0, 0.45, 1],
  );

  @override
  Widget build(BuildContext context) => PhoneBars(
        on: gradient.colors.last,
        child: Stack(
          children: [Positioned.fill(child: NightStars(words: words)), child],
        ),
      );
}

/// السماء وحدها: تدرّجها ونجومها.
class NightStars extends StatefulWidget {
  const NightStars({super.key, this.words});

  /// انظر [NightSkyPainter.words].
  final Rect? words;

  @override
  State<NightStars> createState() => _NightStarsState();
}

class _NightStarsState extends State<NightStars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (NightSky.animate && !reduce && !_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: NightSky.gradient),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(
                size: Size.infinite,
                painter: NightSkyPainter(_c.value, words: widget.words)),
          ),
        ),
      );
}

/// النجوم وزخرفة النجمة الثمانية. [t] موضع التلألؤ في دورته (0..1).
class NightSkyPainter extends CustomPainter {
  const NightSkyPainter(this.t, {this.words});
  final double t;

  /// حيث يُكتب الكلام، بالنسبة إلى السماء (0..1): لا نجمة فيه، فقد تبدو نقطةً
  /// على حرف.
  final Rect? words;

  static final _stars = () {
    final r = Random(11);
    return [
      for (var i = 0; i < 46; i++)
        (
          r.nextDouble(),
          r.nextDouble() * 0.7,
          0.6 + r.nextDouble() * 1.6,
          r.nextDouble()
        )
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    paintOctagrams(canvas, size, AppColors.gold.withValues(alpha: 0.05));
    // النجوم
    final p = Paint();
    for (final (x, y, s, phase) in _stars) {
      if (words?.contains(Offset(x, y)) ?? false) continue;
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * sin((t + phase) * pi * 2));
      p.color = Colors.white.withValues(alpha: 0.25 + 0.55 * tw);
      paintStar(canvas, Offset(x * size.width, y * size.height), s, p);
    }
  }

  @override
  bool shouldRepaint(NightSkyPainter old) => old.t != t || old.words != words;
}

/// نجمة مركزها [at]، و[size] من 0.5 إلى 2.2. لها أربعة أطراف: المستديرة البيضاء
/// تبدو بجوار الكلام نقطةً من حروفه. وأصغرها غبار أدقّ من نقطة أي حرف.
void paintStar(Canvas canvas, Offset at, double size, Paint paint) {
  if (size < 0.85) {
    canvas.drawCircle(at, size, paint);
    return;
  }
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(size * 2.3)
    ..drawPath(_star, paint)
    ..restore();
}

final _star = Path()
  ..moveTo(0, -1)
  ..quadraticBezierTo(0.14, -0.14, 1, 0)
  ..quadraticBezierTo(0.14, 0.14, 0, 1)
  ..quadraticBezierTo(-0.14, 0.14, -1, 0)
  ..quadraticBezierTo(-0.14, -0.14, 0, -1)
  ..close();

/// زخرفة: نجوم ثمانية في شبكة، بخطوط لونها [color].
void paintOctagrams(Canvas canvas, Size size, Color color) {
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  const cell = 92.0;
  for (var y = -cell / 2; y < size.height + cell; y += cell) {
    for (var x = -cell / 2; x < size.width + cell; x += cell) {
      for (final turn in const [0, pi / 4]) {
        canvas.drawPath(
            Path()
              ..addPolygon([
                for (var i = 0; i < 4; i++)
                  Offset(x, y) +
                      Offset.fromDirection(turn + i * pi / 2, cell * 0.32)
              ], true),
            line);
      }
    }
  }
}

/// كبسولة زجاجية صغيرة (عدّاد النجوم، الأيام المتتالية…).
/// [dark] فوق سماء داكنة؛ وإلا كبسولة بيضاء بنص كحلي فوق سماء النهار.
class GlassPill extends StatelessWidget {
  const GlassPill(
      {super.key, required this.icon, required this.label, this.dark = true});

  final String icon;
  final String label;
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.18)
                  : AppColors.navy.withValues(alpha: 0.08)),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3)),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmojiOrText(icon, size: 17),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: dark ? AppColors.cream : AppColors.navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

/// ينبض ما بداخله بهدوء (يكبر ويصغر): «المسني!» لأهم زر في الشاشة.
class Breathing extends StatefulWidget {
  const Breathing({
    super.key,
    required this.child,
    this.amount = 0.07,
    this.period = const Duration(milliseconds: 1500),
  });

  final Widget child;

  /// كم يكبر (0 = ساكن).
  final double amount;
  final Duration period;

  /// يُطفأ في الاختبارات لأن النبض لا ينتهي.
  static bool animate = true;

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _beat();
  }

  @override
  void didUpdateWidget(Breathing old) {
    super.didUpdateWidget(old);
    _beat();
  }

  void _beat() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!Breathing.animate || reduce || widget.amount == 0) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: Tween(begin: 1.0, end: 1 + widget.amount)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: widget.child,
      );
}

/// شريط تقدّم سميك بلمعة، يمتلئ بحركة.
class GlossyBar extends StatelessWidget {
  const GlossyBar({
    super.key,
    required this.value,
    this.height = 14,
    this.color = AppColors.deepGold,
    this.track = AppColors.track,
  });

  final double value;
  final double height;

  /// ما امتلأ منه، وما بقي: لا يتشابهان، فلا يُظنّ الفارغ مليانًا.
  final Color color, track;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Container(
          height: height,
          decoration: BoxDecoration(
            color: track,
            borderRadius: BorderRadius.circular(height),
            border: Border.all(
                color: track == AppColors.track
                    ? AppColors.navy.withValues(alpha: 0.14)
                    : Colors.white.withValues(alpha: 0.35)),
          ),
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: v == 0 ? 0.0001 : v,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [shade(color, 0.12), color],
                ),
              ),
              alignment: Alignment.topCenter,
              padding: EdgeInsets.fromLTRB(
                  height * 0.5, height * 0.2, height * 0.5, 0),
              child: Container(
                height: height * 0.22,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ),
        ),
      );
}

/// يهتزّ ما بداخله يمينًا ويسارًا كلما تغيّر [trigger]: «ليس هذا» بلا كلمة لوم.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (old.trigger != widget.trigger && !reduce) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.translate(
          offset: Offset(sin(_c.value * pi * 6) * 10 * (1 - _c.value), 0),
          child: child,
        ),
        child: widget.child,
      );
}

/// أيقونة مجسّمة من assets/brand/icons باسمها.
class Icon3D extends StatelessWidget {
  const Icon3D(this.name, {super.key, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/icons/$name.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
}
