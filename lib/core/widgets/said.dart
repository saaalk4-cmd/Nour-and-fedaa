import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'text_fit.dart';

/// جواب قصير لما فعله: ما منعه، أو ما تمّ ([done]). علامة ملوّنة وكلام عريض في بطاقته،
/// فلا يشبه كلام الصفحة من حوله. (والخبر الذي يملأ الصفحة: `LanternNote`.)
class Said extends StatefulWidget {
  const Said(this.text,
      {super.key, this.done = false, this.spoken = true, this.place});

  final String text;
  final bool done;

  /// ينطقه قارئ الشاشة فور ظهوره.
  final bool spoken;

  /// ما يأتي معه أمامه وهو فيه.
  final BuildContext? place;

  @override
  State<Said> createState() => _SaidState();
}

/// [field] وتحتها ما يُقال عنها ([said])، ويأتيان معًا أمام من لمس الزر، ولو أعاد لمسه:
/// [asked] عدد لمساته.
class SaidUnder extends StatelessWidget {
  const SaidUnder(
      {super.key, required this.field, required this.said, this.asked = 0});

  final Widget field;
  final String? said;
  final int asked;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          if (said case final said?) ...[
            const SizedBox(height: 8),
            Said(said, key: ValueKey(asked), place: context),
          ],
        ],
      );
}

class _SaidState extends State<Said> with WidgetsBindingObserver {
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _comeToView();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _typing = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(Said old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _comeToView();
  }

  /// أُغلق الكيبورد بعد ظهوره، فتغيّرت الصفحة من حوله.
  @override
  void didChangeMetrics() {
    final typing = View.of(context).viewInsets.bottom > 0;
    if (_typing && !typing) _comeToView();
    _typing = typing;
  }

  /// قد يظهر بعيدًا عن الزر الذي لمسه، أو تحت الكيبورد، فتأتي به الصفحة إليه.
  void _comeToView() {
    if (!widget.spoken) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = (widget.place ?? context).findRenderObject()! as RenderBox;
      box.showOnScreen(
          rect: (Offset.zero & box.size).inflate(12),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final Said(:text, :done, :spoken) = widget;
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
