import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// حبر كل كلام رُسم من قبل: الكلمة نفسها تعود في شاشات كثيرة.
final _known = <String, Rect?>{};

/// أين يقع حبر [p] فعلًا. نرسمه وننظر: التشكيل يخرج عن مربع السطر، ولا يذكره
/// Flutter في مقاساته. (null: فراغ، أو كلام فيه صورة.)
Future<Rect?> _inkOf(WidgetTester t, RenderParagraph p) async {
  final words = p.text.toPlainText();
  if (words.trim().isEmpty || words.contains('\uFFFC')) return null;
  final id = '$words ${p.text.style} ${p.textScaler.scale(1000)} '
      '${p.textScaler.scale(p.text.style?.fontSize ?? 14)} '
      '${p.constraints} ${p.textAlign}';
  if (_known.containsKey(id)) return _known[id];
  final painter = TextPainter(
    text: p.text,
    textAlign: p.textAlign,
    textDirection: p.textDirection,
    textScaler: p.textScaler,
    maxLines: p.maxLines,
    strutStyle: p.strutStyle,
    textWidthBasis: p.textWidthBasis,
    textHeightBehavior: p.textHeightBehavior,
  )..layout(minWidth: p.constraints.minWidth, maxWidth: p.constraints.maxWidth);
  // يبدأ الرسم بعد هذا الهامش، ليظهر ما خرج عن المربع.
  const around = 60;
  final width = painter.width.ceil() + 2 * around;
  final height = painter.height.ceil() + 2 * around;
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), Offset(around.toDouble(), around.toDouble()));
  painter.dispose();
  final picture = recorder.endRecording();
  final pixels = (await t.runAsync(() async {
    final image = await picture.toImage(width, height);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!;
  }))!;
  picture.dispose();
  Rect? ink;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (pixels.getUint8((y * width + x) * 4 + 3) < 70) continue;
      final dot =
          Rect.fromLTWH((x - around).toDouble(), (y - around).toDouble(), 1, 1);
      ink = ink?.expandToInclude(dot) ?? dot;
    }
  }
  return _known[id] = ink;
}

/// أين يقع حبر الكلام [words] على الشاشة.
Future<Rect> inkOnScreen(WidgetTester t, Finder words) async {
  final p = t.renderObject<RenderParagraph>(
      find.descendant(of: words, matching: find.byType(RichText)));
  return MatrixUtils.transformRect(
      p.getTransformTo(null), (await _inkOf(t, p))!);
}

/// البطاقة الملوّنة التي كُتب عليها [p]، وما بداخل إطارها. (null: كُتب على الصفحة
/// نفسها، كحروف البالونات، أو بينه وبين البطاقة قائمة تُمرَّر.)
(RenderBox, Rect)? _cardOf(RenderParagraph p, Size screen) {
  bool shows(Color? color) => color != null && color.a > 0.3;
  for (RenderObject? o = p.parent; o != null; o = o.parent) {
    if (o is RenderAbstractViewport) return null;
    final painted = switch (o) {
      RenderDecoratedBox(:final BoxDecoration decoration) =>
        shows(decoration.color) || decoration.gradient != null,
      RenderDecoratedBox(:final ShapeDecoration decoration) =>
        shows(decoration.color) || decoration.gradient != null,
      RenderPhysicalShape(:final color) => shows(color),
      RenderPhysicalModel(:final color) => shows(color),
      _ => false,
    };
    if (!painted) continue;
    final card = o as RenderBox;
    if (card.size.height > screen.height / 2) return null;
    final border = switch (o) {
      RenderDecoratedBox(:final BoxDecoration decoration) =>
        decoration.border?.dimensions.resolve(TextDirection.ltr),
      _ => null,
    };
    return (
      card,
      (border ?? EdgeInsets.zero).deflateRect(Offset.zero & card.size)
    );
  }
  return null;
}

/// كلام يخرج بعضه عن بطاقته أو يقطع إطارها، ولو كسرة تحت آخره أو ضمة فوق أوله.
Future<Set<String>> outsideCards(WidgetTester t) async {
  bool within(Rect card, Rect r) =>
      r.top >= card.top - 0.5 &&
      r.left >= card.left - 0.5 &&
      r.bottom <= card.bottom + 0.5 &&
      r.right <= card.right + 0.5;
  final out = <String>{};
  for (final p
      in t.renderObjectList<RenderParagraph>(find.byType(RichText)).toList()) {
    final on = _cardOf(p, t.view.physicalSize / t.view.devicePixelRatio);
    if (on == null) continue;
    final (card, inside) = on;
    final where = p.getTransformTo(card);
    final em = p.textScaler.scale(p.text.style?.fontSize ?? 14);
    // لا يصل الحبر إلى أبعد من هذا، فلا داعي لرسم ما هو بعيد عن الحافة.
    final farthest = Rect.fromLTRB(-em * 0.3, -em * 0.8,
        p.size.width + em * 0.3, p.size.height + em * 0.6);
    if (within(inside, MatrixUtils.transformRect(where, farthest))) continue;
    final ink = await _inkOf(t, p);
    if (ink != null && !within(inside, MatrixUtils.transformRect(where, ink))) {
      out.add('خارج بطاقته: «${p.text.toPlainText()}»');
    }
  }
  return out;
}
