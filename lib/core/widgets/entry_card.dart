import 'package:flutter/material.dart';

import 'emoji3d.dart';
import 'tactile.dart';

/// مدخل صغير في صف من ثلاثة: رمز فوق واسم من كلمتين تحته، كل كلمة في سطر،
/// فتتساوى البطاقات في الطول. يوفّر مكان الصفوف العريضة حين تكثر المداخل
/// (قسم العربية)، فتظهر الدروس في أول الشاشة.
class EntryCard extends StatelessWidget {
  const EntryCard({
    super.key,
    required this.tapKey,
    required this.color,
    required this.emoji,
    required this.first,
    required this.second,
    required this.onTap,
  });

  final Key tapKey;
  final Color color;
  final String emoji;

  /// كلمتا الاسم، كل واحدة في سطر.
  final String first;
  final String second;
  final VoidCallback onTap;

  static const _size = 16.0;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: tapKey,
        color: color,
        radius: 22,
        depth: 5,
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmojiOrText(emoji, size: 34),
              const SizedBox(height: 6),
              // السطران كاملان دائمًا: يصغران إن ضاقت البطاقة بأطولهما، ومكانهما
              // ثابت فلا تختلف عن أختها.
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(_size) * 2.5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$first\n$second',
                      semanticsLabel: '$first $second',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: _size,
                          height: 1.25,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );
}
