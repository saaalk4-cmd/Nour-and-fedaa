import 'dart:math';

import 'package:flutter/material.dart';

/// يملأ الشاشة بمحتوى [child]، فإن قصرت عنه مُرِّر. و[Expanded] و[Spacer] داخله
/// يأخذان ما زاد من الطول، ولا ينقص ما فيه عن مقاسه الطبيعي.
class FillOrScroll extends StatelessWidget {
  const FillOrScroll({super.key, required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: max(0, box.maxHeight - padding.vertical)),
            child: IntrinsicHeight(child: child),
          ),
        ),
      );
}
