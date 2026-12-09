import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// ميزانية الصور: الموبايل بيفك الصورة بحجمها الكامل في الذاكرة، فصورة
/// ضخمة لشعار صغير بتاكل ميجات على الأجهزة الضعيفة.
void main() {
  testWidgets('no app picture is bigger than the screen needs', (t) async {
    final files = [
      for (final f in Directory('assets/brand').listSync(recursive: true))
        if (f is File && RegExp(r'\.(png|webp|jpg)$').hasMatch(f.path)) f,
    ];
    expect(files, isNotEmpty);
    final sizes = <String, (int, int)>{};
    await t.runAsync(() async {
      for (final f in files) {
        final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
        final frame = await codec.getNextFrame();
        sizes[f.path] = (frame.image.width, frame.image.height);
        frame.image.dispose();
        codec.dispose();
      }
    });
    for (final MapEntry(key: path, value: (w, h)) in sizes.entries) {
      // أكبر حاجة: خلفيات ملء الشاشة 720×1280 وأيقونة المتجر 1024.
      expect(w > h ? w : h, lessThanOrEqualTo(1280), reason: path);
    }
    // الشعار بيظهر بعرض 160 نقطة بالكتير.
    expect(sizes['assets/brand/mark_gold.png']!.$1, lessThanOrEqualTo(640));
  });
}
