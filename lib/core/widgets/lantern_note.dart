import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'celebration.dart';
import 'more_below.dart';
import 'system_bar.dart';
import 'tactile.dart';

/// صفحة ليس فيها إلا خبر: الفانوس، وما حدث، وما يُفعل. و[sign] تقوله بلا كلام، وهي
/// وحدها لمن لا يقرأ ([textFree])، ويقرؤه له قارئ الشاشة.
class LanternNote extends StatelessWidget {
  const LanternNote(
    this.title, {
    super.key,
    this.line,
    this.pose = MascotPose.think,
    this.sign,
    this.textFree = false,
    this.button,
  });

  final String title;
  final String? line;
  final MascotPose pose;
  final IconData? sign;
  final bool textFree;
  final Widget? button;

  static const titleStyle = TextStyle(
      color: AppColors.navy,
      fontSize: 22,
      height: 1.35,
      fontWeight: FontWeight.w800);

  static final lineStyle = TextStyle(
      color: AppColors.navy.withValues(alpha: 0.75),
      fontSize: 17,
      height: 1.5,
      fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final edge = const EdgeInsets.all(24).clearOfSystemBar(context);
    return LayoutBuilder(
      builder: (context, page) => MoreBelow(
        child: SingleChildScrollView(
          padding: edge,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minWidth: double.infinity,
                minHeight: (page.maxHeight - edge.vertical)
                    .clamp(0, double.infinity)
                    .toDouble()),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                textFree
                    ? Semantics(
                        container: true,
                        label: [title, if (line != null) line!].join('. '),
                        excludeSemantics: true,
                        child: _picture)
                    : _picture,
                if (!textFree) ...[
                  const SizedBox(height: 12),
                  _words,
                ],
                if (button != null) ...[const SizedBox(height: 20), button!],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget get _picture => Stack(
        clipBehavior: Clip.none,
        children: [
          Mascot(size: 140, pose: pose),
          if (sign != null)
            PositionedDirectional(
                start: -6, bottom: 0, child: NoteSign(sign!, size: 52)),
        ],
      );

  Widget get _words => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, textAlign: TextAlign.center, style: titleStyle),
            if (line != null) ...[
              const SizedBox(height: 4),
              Text(line!, textAlign: TextAlign.center, style: lineStyle),
            ],
          ],
        ),
      );
}

/// علامة الخبر في دائرة بيضاء.
class NoteSign extends StatelessWidget {
  const NoteSign(this.icon, {super.key, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.gold, width: 2),
        ),
        child: Icon(icon, color: AppColors.warning, size: size * 0.6),
      );
}

/// زر الخبر: صورة وكلمة، ولمن لا يقرأ صورة كبيرة وحدها. و[busy]: يعمل الآن.
class NoteButton extends StatelessWidget {
  const NoteButton(
    this.icon,
    this.label, {
    super.key,
    this.tapKey,
    this.textFree = false,
    this.busy = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Key? tapKey;
  final bool textFree;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = textFree ? 44.0 : 28.0;
    final sign = SizedBox.square(
      dimension: size,
      child: busy
          ? const Padding(
              padding: EdgeInsets.all(3),
              child: CircularProgressIndicator(
                  color: Colors.white, strokeWidth: 4))
          : Icon(icon,
              color: Colors.white,
              size: size,
              semanticLabel: textFree ? label : null),
    );
    return Tactile(
      tapKey: tapKey,
      color: AppColors.navy,
      radius: textFree ? 38 : 24,
      padding: textFree
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      onTap: onTap,
      child: textFree
          ? sign
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                sign,
                const SizedBox(width: 10),
                Flexible(
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
    );
  }
}
