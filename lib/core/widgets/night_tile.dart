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
            painter: const NightSkyPainter(0),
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
