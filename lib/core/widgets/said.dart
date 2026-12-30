import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'text_fit.dart';

/// جواب قصير لما فعله: ما منعه، أو ما تمّ ([done]). علامة ملوّنة وكلام عريض في بطاقته،
/// فلا يشبه كلام الصفحة من حوله. (والخبر الذي يملأ الصفحة: `LanternNote`.)
class Said extends StatelessWidget {
  const Said(this.text, {super.key, this.done = false, this.spoken = true});

  final String text;
  final bool done;

  /// ينطقه قارئ الشاشة فور ظهوره.
  final bool spoken;

  @override
  Widget build(BuildContext context) {
    final color = _color(done);
    return Semantics(
      liveRegion: spoken,
      child: Container(
        padding: roomForMarks(context, [text], _words, 6) +
            const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Color.alphaBlend(color.withValues(alpha: 0.1), Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: _line(text, _sign(done), color),
      ),
    );
  }
}

/// يقول [text] أسفل الصفحة، مكان ما قيل قبله. و[sign] تقوله بلا كلام، وهي وحدها لمن
/// لا يقرأ ([textFree])، ويقرؤه له قارئ الشاشة.
void say(ScaffoldMessengerState page, String text,
    {bool done = false, IconData? sign, bool textFree = false}) {
  final icon = sign ?? _sign(done);
  page
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.white,
      elevation: 8,
      margin: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
      content: textFree
          ? Icon(icon, color: _color(done), size: 44, semanticLabel: text)
          : _line(text, icon, _color(done)),
    ));
}

const _words = TextStyle(
    color: AppColors.navy,
    fontSize: 16,
    height: 1.4,
    fontWeight: FontWeight.w700);

Color _color(bool done) => done ? AppColors.leaf : AppColors.warning;

IconData _sign(bool done) =>
    done ? Icons.check_circle_rounded : Icons.error_rounded;

Widget _line(String text, IconData sign, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(sign, color: color, size: 24),
        const SizedBox(width: 8),
        Flexible(child: Text(text, style: _words)),
      ],
    );
