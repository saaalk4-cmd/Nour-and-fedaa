import 'package:flutter/material.dart';

import 'tactile.dart';

/// زر سماعة مستدير يعيد صوت الحرف، للصغار الذين لا يقرؤون بعد.
class SpeakButton extends StatelessWidget {
  const SpeakButton({
    super.key,
    required this.onTap,
    this.label = 'اسمع الحرف',
    this.size = 30,
  });

  final VoidCallback onTap;
  final String label;

  /// حجم الأيقونة؛ الزر كله أكبر منها بالحشو.
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: label,
        button: true,
        excludeSemantics: true,
        // excludeSemantics يحذف نقرة Tactile، فنعيدها لقارئ الشاشة.
        onTap: onTap,
        child: Tactile(
          color: const Color(0xFF2F7FD8),
          radius: size,
          depth: 4,
          padding: EdgeInsets.all(size * 0.3),
          // الصوت نفسه يكفي، بلا نقرة قبله.
          sound: false,
          onTap: onTap,
          child: Icon(Icons.volume_up_rounded, color: Colors.white, size: size),
        ),
      );
}
