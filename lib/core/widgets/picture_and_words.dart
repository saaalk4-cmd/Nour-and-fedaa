import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'more_below.dart';

/// صفحة فيها صورة وتحتها كلام: تصغر الصورة بقدر ما يحتاجه الكلام، من [most] إلى
/// [least]، فيظهر كله بلا تمرير. وما بقي أطول من الشاشة يُمرَّر، وله سهم.
class PictureAndWords extends StatelessWidget {
  const PictureAndWords({
    super.key,
    required this.page,
    required this.picture,
    required this.words,
    required this.least,
    required this.most,
    this.gap = 16,
    this.padding = EdgeInsets.zero,
  });

  /// مفتاح ما يُمرَّر.
  final Key page;

  /// تملأ الارتفاع الذي يُعطى لها.
  final Widget picture;
  final Widget words;
  final double least;
  final double most;
  final double gap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => MoreBelow(
          child: SingleChildScrollView(
            key: page,
            padding: padding,
            child: _Parts(
              (
                room: box.maxHeight - padding.vertical - gap,
                least: least,
                most: most,
                gap: gap,
              ),
              children: [picture, words],
            ),
          ),
        ),
      );
}

typedef _Fit = ({double room, double least, double most, double gap});

/// يقيس الكلام أولًا، ثم يعطي الصورة ما بقي من الصفحة.
class _Parts extends MultiChildRenderObjectWidget {
  const _Parts(this.fit, {required super.children});

  final _Fit fit;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderParts(fit);

  @override
  void updateRenderObject(BuildContext context, _RenderParts parts) =>
      parts.fit = fit;
}

class _Part extends ContainerBoxParentData<RenderBox> {}

class _RenderParts extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Part>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Part> {
  _RenderParts(this._fit);

  _Fit _fit;
  set fit(_Fit fit) {
    if (fit == _fit) return;
    _fit = fit;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Part) child.parentData = _Part();
  }

  @override
  void performLayout() {
    final wide = constraints.maxWidth;
    final picture = firstChild!, words = lastChild!;
    words.layout(BoxConstraints.tightFor(width: wide), parentUsesSize: true);
    final tall =
        (_fit.room - words.size.height).clamp(_fit.least, _fit.most).toDouble();
    picture.layout(BoxConstraints.tight(Size(wide, tall)));
    final below = tall + _fit.gap;
    (words.parentData! as _Part).offset = Offset(0, below);
    size = constraints.constrain(Size(wide, below + words.size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
