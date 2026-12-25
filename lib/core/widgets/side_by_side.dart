import 'package:flutter/material.dart';

/// شيئان متجاوران بعرض واحد، أو أحدهما تحت الآخر إن قلّ عرض كل منهما عن
/// [least] (ما تظهر به كلماته كاملة مهما كبر الخط).
class SideBySide extends StatelessWidget {
  const SideBySide(this.first, this.second,
      {super.key, required this.least, this.gap = 12});

  final Widget first;
  final Widget second;
  final double least;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => (box.maxWidth - gap) / 2 < least
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [first, SizedBox(height: gap), second])
            : Row(children: [
                Expanded(child: first),
                SizedBox(width: gap),
                Expanded(child: second),
              ]),
      );
}
