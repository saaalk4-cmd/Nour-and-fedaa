import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/theme/app_theme.dart';
import '../../data/quran/quran_source.dart';
import '../../domain/arabic_digits.dart';

/// ما يراه الطفل من آية غطّاها ليختبر حفظه: لا شيء، أو أول كلمة، أو الآية كلها.
enum AyahPeek {
  covered,
  firstWord,
  open;

  /// كل لمسة تكشف أكثر، والأخيرة تغطيها من جديد.
  AyahPeek next(String ayah) => switch (this) {
        // آية من كلمة أو كلمتين: أول كلمة منها تكفي لكشفها كلها.
        covered => ayah.split(' ').length <= 2 ? open : firstWord,
        firstWord => open,
        open => covered,
      };
}

/// آيات متتابعة بخط المصحف كما هي من المصدر، مع تمييز الآية التي تُتلى.
/// يمكن تغطية الآيات ليختبر الطفل حفظه: يبقى رقم الآية ظاهرًا، وفي مكان
/// كلماتها شريط، ولا يتغير موضع أي كلمة عند التغطية والكشف.
class AyahText extends StatelessWidget {
  const AyahText({
    super.key,
    required this.ayahs,
    required this.paragraph,
    this.textKey,
    this.current,
    this.peek,
    this.onTap,
    this.fontSize = 28,
  });

  final List<Ayah> ayahs;

  /// للوصول إلى موضع كل آية على الشاشة ([lineRects]).
  final GlobalKey paragraph;
  final Key? textKey;

  /// ترتيب الآية التي تُتلى الآن في [ayahs].
  final int? current;

  /// ما يظهر من كل آية حسب ترتيبها (null = لا تغطية).
  final AyahPeek Function(int i)? peek;
  final ValueChanged<int>? onTap;
  final double fontSize;

  /// خط Amiri Quran: رسم المصحف بعلامات الضبط كاملة (رخصة OFL).
  static TextStyle style({double size = 28, bool on = false}) => TextStyle(
        fontFamily: 'AmiriQuran',
        fontSize: size,
        height: 2.2,
        color: AppColors.navy,
        backgroundColor: on ? AppColors.gold.withValues(alpha: 0.35) : null,
      );

  static String _number(Ayah a) => ' ﴿${displayDigits(a.numberInSurah)}﴾ ';

  /// موضع أول حرف من الآية [i] في النص كله.
  static int _start(List<Ayah> ayahs, int i) =>
      ayahs.take(i).fold(0, (n, a) => n + a.text.length + _number(a).length);

  static RenderParagraph? _render(GlobalKey paragraph) {
    final r = paragraph.currentContext?.findRenderObject();
    return r is RenderParagraph ? r : null;
  }

  /// أسطر الآية [i] على الشاشة بإحداثيات النص، من الحرف [from] منها.
  static List<Rect> lineRects(GlobalKey paragraph, List<Ayah> ayahs, int i,
      {int from = 0}) {
    final p = _render(paragraph);
    if (p == null) return const [];
    final start = _start(ayahs, i);
    final lines = <Rect>[];
    for (final b in p.getBoxesForSelection(TextSelection(
        baseOffset: start + from,
        extentOffset: start + ayahs[i].text.length))) {
      final r = b.toRect();
      if (lines.isNotEmpty && (lines.last.center.dy - r.center.dy).abs() < 8) {
        lines.last = lines.last.expandToInclude(r);
      } else {
        lines.add(r);
      }
    }
    return lines;
  }

  /// أول حرف مغطّى من الآية (null = كلها ظاهرة).
  int? _coveredFrom(int i) => switch (peek?.call(i)) {
        AyahPeek.covered => 0,
        AyahPeek.firstWord => ayahs[i].text.indexOf(' '),
        _ => null,
      };

  void _tapped(Offset at) {
    final p = _render(paragraph);
    if (p == null) return;
    final offset = p.getPositionForOffset(at).offset;
    var i = ayahs.length - 1;
    while (i > 0 && _start(ayahs, i) > offset) {
      i--;
    }
    onTap!(i);
  }

  @override
  Widget build(BuildContext context) {
    final covers = [for (var i = 0; i < ayahs.length; i++) _coveredFrom(i)];
    final text = KeyedSubtree(
      key: paragraph,
      child: Text.rich(
        key: textKey,
        textAlign: TextAlign.center,
        TextSpan(children: [
          for (final (i, a) in ayahs.indexed)
            if (covers[i] case final int from)
              TextSpan(style: style(size: fontSize), children: [
                if (from > 0) TextSpan(text: a.text.substring(0, from)),
                TextSpan(
                    text: a.text.substring(from),
                    semanticsLabel: 'آية مخفية',
                    style: const TextStyle(color: Colors.transparent)),
                TextSpan(text: _number(a)),
              ])
            else
              TextSpan(
                text: '${a.text}${_number(a)}',
                style: style(size: fontSize, on: current == i),
              ),
        ]),
      ),
    );
    final body = covers.every((c) => c == null)
        ? text
        : CustomPaint(
            foregroundPainter: _Covers(
              paragraph: paragraph,
              ayahs: ayahs,
              from: covers,
              current: current,
              thick: MediaQuery.textScalerOf(context).scale(fontSize) * 0.95,
            ),
            child: text,
          );
    return onTap == null
        ? body
        : GestureDetector(
            // زر التلاوة يغني قارئ الشاشة عن لمس موضع في النص.
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _tapped(d.localPosition),
            child: body,
          );
  }
}

/// شريط مستدير في مكان كلمات كل آية مغطّاة، وذهبي للآية التي تُتلى.
class _Covers extends CustomPainter {
  const _Covers({
    required this.paragraph,
    required this.ayahs,
    required this.from,
    required this.current,
    required this.thick,
  });

  final GlobalKey paragraph;
  final List<Ayah> ayahs;
  final List<int?> from;
  final int? current;
  final double thick;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < ayahs.length; i++) {
      final f = from[i];
      if (f == null) continue;
      final bar = Paint()
        ..color = i == current
            ? AppColors.gold.withValues(alpha: 0.75)
            : const Color(0xFFDCD6E8);
      for (final r in AyahText.lineRects(paragraph, ayahs, i, from: f)) {
        if (r.width < 6) continue;
        final h = min(thick, r.height);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                // حروف الخط أسفل منتصف سطره، فينزل الشريط إليها.
                Rect.fromCenter(
                    center: r.center.translate(0, h * 0.32),
                    width: r.width - 4,
                    height: h),
                Radius.circular(h * 0.35)),
            bar);
      }
    }
  }

  @override
  bool shouldRepaint(_Covers old) => true;
}
