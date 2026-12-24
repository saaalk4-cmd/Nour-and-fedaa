import 'package:flutter/material.dart';

import '../../core/widgets/emoji3d.dart';
import '../../domain/story.dart';

/// غلاف القصة: أول مشهد مرسوم، أو لوحة ملوّنة عليها أيقونتها لو بلا رسوم
/// (قصص الأنبياء عليهم السلام: لا نرسم الأنبياء، فالغلاف رمز من القصة).
class StoryCover extends StatelessWidget {
  const StoryCover({super.key, required this.story});

  final Story story;

  static const _palettes = [
    [Color(0xFF5DB7E8), Color(0xFF2F6FB3)],
    [Color(0xFF4CC3A6), Color(0xFF1F8A7A)],
    [Color(0xFFF6B25E), Color(0xFFDB6F45)],
    [Color(0xFFA58BE0), Color(0xFF6A4FB5)],
    [Color(0xFF8FD46B), Color(0xFF4E9F3D)],
  ];

  /// لوحة ألوان ثابتة لكل قصة (الغلاف ومشاهدها بلا رسوم بنفس الألوان).
  static List<Color> paletteFor(Story s) =>
      _palettes[s.id.codeUnits.fold(0, (a, b) => a + b) % _palettes.length];

  @override
  Widget build(BuildContext context) {
    final image = story.scenes.first.image;
    if (image != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.asset(image,
            key: Key('story_cover_${story.id}'),
            cacheWidth: 420,
            fit: BoxFit.cover),
      );
    }
    final pick = paletteFor(story);
    return Container(
      key: Key('story_icon_${story.id}'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: pick,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: -18,
            right: -14,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.16),
              ),
            ),
          ),
          Positioned(
            bottom: -22,
            left: -16,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                Colors.white.withValues(alpha: 0.5),
                Colors.white.withValues(alpha: 0),
              ]),
            ),
            child: EmojiOrText(story.icon, size: 56),
          ),
        ],
      ),
    );
  }
}
