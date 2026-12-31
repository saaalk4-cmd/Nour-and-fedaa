import 'dart:math';
import 'dart:ui' show PictureRecorder;

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/core/widgets/night_tile.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/core/widgets/world_sky.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/contrast.dart';
import 'helpers/phone_bars.dart';

/// ما يُكتب على السماء يُقرأ حيثما وصل في التمرير، تحته سحابة أو صفاء.
void main() {
  setUpAll(loadAppFont);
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

  // تحت شريط عنوان لا يعرف جسم الصفحة ارتفاع شريط الهاتف، فكان الهلال يقف وراء
  // الساعة.
  for (final part in [DayPart.noon, DayPart.evening]) {
    testWidgets('the ${part.name} sky keeps its light away from the clock',
        (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.view.padding = t.view.viewPadding = phoneBars;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(),
          body:
              WorldSky(part: part, sunX: 0.13, child: const SizedBox.expand()),
        ),
      ));
      final sky = await photo(t);
      const moon = Color(0xFFFFE3A3), sun = Color(0xFFFFD45C);
      final light = [
        for (var dot = 0; dot < sky.width * sky.height; dot++)
          if (sky[dot] case moon || sun) dot ~/ sky.width / 2,
      ];
      expect(light, isNotEmpty);
      expect(light.reduce(min), greaterThan(34), reason: 'أسفل الساعة 30');
    });
  }

  // نقطة مستديرة بجوار كلام أبيض تبدو من حروفه، فتُقرأ «ركن» «زكن».
  testWidgets('no star passes for the dot of a letter', (t) async {
    const size = Size(360, 760), ratio = 4;
    final width = size.width.round() * ratio;
    final light = await t.runAsync(() async {
      final recorder = PictureRecorder();
      const NightSkyPainter(0)
          .paint(Canvas(recorder)..scale(ratio.toDouble()), size);
      final image = await recorder
          .endRecording()
          .toImage(width, size.height.round() * ratio);
      final pixels = await image.toByteData();
      // زخرفة السماء أبهت من هذا.
      return [
        for (var i = 3; i < pixels!.lengthInBytes; i += 4)
          pixels.getUint8(i) > 60
      ];
    });

    var stars = 0;
    final round = <String>[];
    for (var first = 0; first < light!.length; first++) {
      if (!light[first]) continue;
      final its = <int>[], next = [first];
      light[first] = false;
      while (next.isNotEmpty) {
        final p = next.removeLast();
        its.add(p);
        for (final q in [p - 1, p + 1, p - width, p + width]) {
          if (q < 0 || q >= light.length || !light[q]) continue;
          light[q] = false;
          next.add(q);
        }
      }
      stars++;
      final xs = [for (final p in its) p % width];
      final ys = [for (final p in its) p ~/ width];
      final wide = xs.reduce(max) - xs.reduce(min) + 1;
      final tall = ys.reduce(max) - ys.reduce(min) + 1;
      // ما دون ذلك غبار أصغر من نقطة أي حرف.
      if (max(wide, tall) <= 1.75 * ratio) continue;
      // الدائرة تملأ من مربعها 0.79، والنجمة بأطرافها أقل من نصفه.
      final filled = its.length / (wide * tall);
      if (filled > 0.6) {
        round.add('${(wide / ratio).toStringAsFixed(1)} بكسل '
            '${filled.toStringAsFixed(2)}');
      }
    }
    expect(stars, greaterThan(30));
    expect(round, isEmpty, reason: round.join('، '));
  });

  testWidgets('the stars of a night tile stay off its words', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    Future<void> show(String title, String line, double picture) =>
        t.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ListView(padding: const EdgeInsets.all(20), children: [
                NightTile(
                    tapKey: const Key('tile'),
                    picture: SizedBox(width: picture, height: 62),
                    title: title,
                    line: line,
                    onTap: () {}),
              ]),
            ),
          ),
        ));

    for (final width in [360.0, 800.0]) {
      t.view.physicalSize = Size(width, 200);
      for (final (title, line, picture) in [
        ('ركن الاستماع', 'سور وقصص قبل النوم', 62.0),
        ('سماء حفظي', 'لكل سورة فانوس. نوّره!', 94.0),
        ('سماء حفظي', 'نوّرت 38 من 38', 94.0),
      ]) {
        await show(title, line, picture);
        final words = [
          for (final text in [title, line])
            if (t.renderObject<RenderParagraph>(find.text(text)) case final p)
              for (final box in p.getBoxesForSelection(
                  TextSelection(baseOffset: 0, extentOffset: text.length)))
                box.toRect().shift(p.localToGlobal(Offset.zero)),
        ];
        // ثم الباب بلا كلام: ما وقع حيث كان.
        await show('', '', picture);
        final sky = await photo(t);
        final dot = sky.width / width;
        // لون الباب في صفّه كله واحد، وأعتم ما فيه هو (والزخرفة أفتح منه قليلًا).
        Color face(int y) => [
              for (final x in [0.3, 0.4, 0.5, 0.6, 0.7])
                sky[y * sky.width + (x * sky.width).round()]
            ].reduce(
                (a, b) => a.computeLuminance() < b.computeLuminance() ? a : b);
        final stars = {
          for (final box in words)
            for (var y = (box.top * dot).ceil(); y < box.bottom * dot; y++)
              for (var x = (box.left * dot).ceil(); x < box.right * dot; x++)
                if (contrast(sky[y * sky.width + x], face(y)) > 1.5)
                  Offset((x / dot / 6).roundToDouble() * 6,
                      (y / dot / 6).roundToDouble() * 6),
        };
        expect(words, isNotEmpty);
        expect(stars, isEmpty, reason: '«$line» على عرض $width');
      }
    }
  });
}
