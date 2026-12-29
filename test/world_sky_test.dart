import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/core/widgets/world_sky.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';

/// ما يُكتب على السماء يُقرأ حيثما وصل في التمرير، تحته سحابة أو صفاء.
void main() {
  const size = Size(360, 760);

  /// أقل تباين لـ[ink] مع السماء من [from] إلى [to] (نسبة من طول الشاشة)، والسحاب
  /// في مواضعه كلها. ولا نحسب النقاط القليلة: النجوم والهلال.
  Future<double> least(WidgetTester t, DayPart part, Color ink,
      {double from = 0, double to = 1, Color? over}) async {
    final all = <double>[];
    for (var i = 0; i < 6; i++) {
      final sky = await photo(t);
      for (var y = (from * sky.height).round(); y < to * sky.height; y += 8) {
        for (var x = 0; x < sky.width; x += 8) {
          final at = sky[y * sky.width + x];
          all.add(
              contrast(ink, over == null ? at : Color.alphaBlend(over, at)));
        }
      }
      // السحابة تعبر الشاشة في دقيقة ونصف.
      await t.pump(const Duration(seconds: 15));
    }
    all.sort();
    return all[all.length ~/ 100];
  }

  for (final part in DayPart.values) {
    testWidgets('words on the ${part.name} sky are clear at any height',
        (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      WorldSky.animate = NightSky.animate = true;
      addTearDown(() => WorldSky.animate = NightSky.animate = false);
      await t.pumpWidget(Directionality(
          textDirection: TextDirection.rtl,
          child: WorldSky(part: part, child: const SizedBox.expand())));

      expect(await least(t, part, WorldSky.ink(part)), greaterThan(3),
          reason: 'عنوان على السماء');
      // «السلام عليكم» أعلى الصفحة، ولا ينزل عنه.
      expect(
          await least(t, part, WorldSky.accent(part), to: 0.3), greaterThan(3),
          reason: 'السطر الصغير فوق اسم الطفل');
      final card = WorldSky.glass(part);
      expect(await least(t, part, WorldSky.ink(part), over: card),
          greaterThan(4.5),
          reason: 'كلام صغير في بطاقة');
      expect(await least(t, part, WorldSky.accent(part), over: card),
          greaterThan(3),
          reason: 'عنوان ذهبي في بطاقة');
    });
  }
}
