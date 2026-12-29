import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'tactile.dart';

/// باب إلى شاشة ليلية: سماء بنجومها، وصورة ما وراء الباب، واسمه وسطر عنه.
class NightTile extends StatelessWidget {
  const NightTile({
    super.key,
    required this.tapKey,
    required this.picture,
    required this.title,
    required this.line,
    required this.onTap,
    this.color = const Color(0xFF26346F),
    this.lineKey,
  });

  final Key tapKey;
  final Widget picture;
  final String title;
  final String line;
  final VoidCallback onTap;
  final Color color;
  final Key? lineKey;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: tapKey,
        color: color,
        border: AppColors.gold,
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: CustomPaint(
            painter: const _TileSky(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              child: Row(
                children: [
                  ExcludeSemantics(child: picture),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                color: Color(0xFFFFE9BE),
                                fontSize: 23,
                                height: 1.3,
                                fontWeight: FontWeight.w800)),
                        Text(line,
                            key: lineKey,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                height: 1.4,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: Colors.white, size: 34),
                ],
              ),
            ),
          ),
        ),
      );
}

/// نجوم الباب: حول الصورة وعند السهم، ولا نجمة خلف الكلام.
class _TileSky extends CustomPainter {
  const _TileSky();

  /// (البعد عن طرف الباب، موضعها من ارتفاعه، حجمها)
  static const _nearPicture = [
    (9.0, 0.2, 1.5),
    (11.0, 0.78, 1.0),
    (33.0, 0.06, 0.9),
    (47.0, 0.94, 1.2),
    (72.0, 0.1, 1.7),
    (84.0, 0.86, 0.9),
  ];
  static const _nearArrow = [
    (10.0, 0.62, 1.0),
    (17.0, 0.2, 1.9),
    (30.0, 0.86, 1.4),
    (46.0, 0.14, 1.1),
    (74.0, 0.07, 0.9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    paintOctagrams(canvas, size, AppColors.gold.withValues(alpha: 0.05));
    void star(double x, double y, double s) => paintStar(
        canvas,
        Offset(x, y * size.height),
        s,
        Paint()..color = Colors.white.withValues(alpha: 0.3 + 0.28 * s));
    for (final (x, y, s) in _nearPicture) {
      star(size.width - x, y, s);
    }
    for (final (x, y, s) in _nearArrow) {
      star(x, y, s);
    }
  }

  @override
  bool shouldRepaint(_TileSky old) => false;
}
