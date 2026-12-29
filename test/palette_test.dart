import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/features/hifz/lantern.dart' show hifzGreen;
import 'package:buraq/features/home/sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';

/// ألوان التطبيق: ما يُكتب عليها، وما تُكتب هي عليه، يُقرأ كله. وثلاثة إلى واحد
/// حدّ الكلام الكبير والأيقونات.
void main() {
  const bright = {
    'leaf': AppColors.leaf,
    'orange': AppColors.orange,
    'pink': AppColors.pink,
    'blue': AppColors.blue,
    'violet': AppColors.violet,
    'emerald': AppColors.emerald,
  };

  /// منتصف الزر، وفوقه لمعته: أفتح ما يقف عليه كلامه.
  Color lit(Color c) => shade(c, 0.05);

  test('white is read on every bright colour, even where a button is lit', () {
    for (final MapEntry(key: name, value: c) in bright.entries) {
      expect(AppColors.on(c), Colors.white, reason: name);
      expect(contrast(Colors.white, lit(c)), greaterThan(3), reason: name);
    }
  });

  test('white is read on every section', () {
    for (final s in [...appSections, ...subSections]) {
      expect(contrast(Colors.white, lit(s.tile)), greaterThan(3), reason: s.id);
    }
  });

  test('every bright colour is read on white, on cream and in a bar', () {
    for (final MapEntry(key: name, value: c) in {
      ...bright,
      'deepGold': AppColors.deepGold,
      'hifzGreen': hifzGreen,
    }.entries) {
      for (final paper in [Colors.white, AppColors.cream, AppColors.track]) {
        expect(contrast(c, paper), greaterThan(3), reason: '$name on $paper');
      }
    }
  });

  test('on gold it is navy that is written', () {
    for (final c in [AppColors.gold, AppColors.sun]) {
      expect(AppColors.on(c), AppColors.navy);
      expect(contrast(AppColors.navy, c), greaterThan(4.5));
    }
  });
}
