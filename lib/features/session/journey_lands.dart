import 'package:flutter/material.dart';

/// أرض من أراضي رحلة براق: لكل وحدة مكان مرسوم يسافر إليه الطفل.
/// الرسومات من كانفا (زخرفية فقط: بلا نص ولا أشخاص)، والترتيب ثابت في كل
/// المستويات، فالوحدة الأولى دائمًا واحة النخيل والسابعة مدينة النور.
class JourneyLand {
  const JourneyLand(this.name, this.asset, this.tint, this.props,
      {this.night = false});

  final String name;
  final String asset;

  /// لون أرضية الطريق في هذه الأرض.
  final Color tint;

  /// زينة صغيرة على جانبي الطريق.
  final List<String> props;

  /// سماؤها ليل: ما يُكتب فوقها فاتح.
  final bool night;
}

const journeyLands = <JourneyLand>[
  JourneyLand('واحة النخيل', 'assets/brand/lands/land1.webp', Color(0xFFF6E6C2),
      ['🌴', '🐪', '🌵']),
  JourneyLand('وادي الزهور', 'assets/brand/lands/land2.webp', Color(0xFFE6F4D6),
      ['🌷', '🦋', '🌼']),
  JourneyLand('جبال الشلالات', 'assets/brand/lands/land3.webp',
      Color(0xFFD8EEF0), ['🌲', '⛰️', '💧']),
  JourneyLand('شاطئ اللؤلؤ', 'assets/brand/lands/land4.webp', Color(0xFFD6EEF8),
      ['🐚', '⛵', '🦀']),
  JourneyLand('الغابة الخضراء', 'assets/brand/lands/land5.webp',
      Color(0xFFDCEFD2), ['🌳', '🍄', '🐦']),
  JourneyLand('صحراء النجوم', 'assets/brand/lands/land6.webp',
      Color(0xFFE6DEF5), ['⭐', '🌙', '🏕️'],
      night: true),
  JourneyLand('مدينة النور', 'assets/brand/lands/land7.webp', Color(0xFFFCEBD0),
      ['🕌', '✨', '🌟']),
];

JourneyLand landForUnit(int unit) =>
    journeyLands[(unit - 1) % journeyLands.length];

/// مصفوفة تقليل التشبّع: 0 رمادي تمامًا، و1 الألوان كما هي.
ColorFilter saturationFilter(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final i = 1 - s;
  return ColorFilter.matrix(<double>[
    r * i + s, g * i, b * i, 0, 0, //
    r * i, g * i + s, b * i, 0, 0, //
    r * i, g * i, b * i + s, 0, 0, //
    0, 0, 0, 1, 0,
  ]);
}
