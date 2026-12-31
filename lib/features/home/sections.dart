import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/repositories/settings_repository.dart';

class AppSection {
  const AppSection(
    this.id,
    this.emoji,
    this.title,
    this.color, {
    this.soon = false,
    this.icon,
    this.parent,
    Color? tile,
  }) : tile = tile ?? color;

  final String id;
  final String emoji;
  final String title;
  final Color color;

  /// قسم يُبنى في مرحلة لاحقة (يظهر مقفولًا).
  final bool soon;

  /// اسم أيقونة مجسّمة في assets/brand/icons (بدل الإيموجي) إن وُجدت.
  final String? icon;

  /// لون بلاطة القسم الزاهي في «عالمي» (لكل قسم لونه يعرفه الطفل به).
  final Color tile;

  /// القسم الذي يُفتح منه هذا القسم الفرعي (انظر [subSections]).
  final String? parent;

  String? get iconAsset => icon == null ? null : 'assets/brand/icons/$icon.png';
}

/// أقسام المحتوى (الفئات الأكبر من البراعم).
const appSections = <AppSection>[
  AppSection(SectionIds.quran, '📖', 'قرآني', Color(0xFF1F3A5F),
      icon: 'quran', tile: AppColors.emerald),
  AppSection(SectionIds.prayer, '🕌', 'صلاتي', Color(0xFFCC6E4C),
      icon: 'prayer', tile: AppColors.blue),
  AppSection(
      SectionIds.aqeedah, '🌙', 'ما لا يسع الطفل جهله', Color(0xFF4E7D6B),
      icon: 'aqeedah', tile: AppColors.violet),
  AppSection(SectionIds.arabic, '🔤', 'عربيتي', Color(0xFF3F5F9E),
      icon: 'arabic', tile: AppColors.orange),
  AppSection(SectionIds.adhkar, '🤲', 'أذكاري', Color(0xFF7A6BB0),
      icon: 'adhkar', tile: AppColors.pink),
  AppSection(SectionIds.akhlaq, '🌿', 'أخلاقي', Color(0xFF5F8F4E),
      icon: 'akhlaq', tile: AppColors.leaf),
];

/// بلاطات البراعم (2–4): وحدات المنهج الصغيرة.
const toddlerTiles = <AppSection>[
  AppSection('t_listen', '🎧', 'أسمع وأردد', Color(0xFFE6DCF2), icon: 'listen'),
  AppSection('t_letters', 'أ ب ت', 'أصوات الحروف', Color(0xFFD6EEE7)),
  AppSection('t_adab', '🌷', 'آدابي', Color(0xFFFBDDD2), icon: 'adab'),
  AppSection('t_know', '🌙', 'أتعرّف على ربي', Color(0xFFFBEBC8),
      icon: 'aqeedah'),
  AppSection('t_salah', '🕌', 'أتعلّم الصلاة', Color(0xFFD9E7F5),
      icon: 'prayer'),
  AppSection('t_akhlaq', '🌿', 'أخلاقي', Color(0xFFDDEBCF), icon: 'akhlaq'),
];

/// أقسام فرعية للناشئة والمراهقين (8–14) تُفتح من داخل قسمها [AppSection.parent]،
/// فلا تظهر بلاطاتها في الرئيسيات، ويظهر مدخلها حين تدخل دروسها المعتمدة.
const subSections = <AppSection>[
  // لونها لون الكلمات الملوّنة في خطوة الآية.
  AppSection(SectionIds.tajweed, '🎙️', 'أحكام التجويد', Color(0xFF17694A),
      icon: 'quran', parent: SectionIds.quran),
  AppSection(SectionIds.fiqh, '🧭', 'فقه عباداتي', Color(0xFF2C5F8D),
      icon: 'prayer', parent: SectionIds.prayer),
  // بنفسجي بلون بطاقة المعنى تحت الآية.
  AppSection(SectionIds.tadabbur, '💡', 'وقفات تدبّر', Color(0xFF5B4B9E),
      icon: 'quran', parent: SectionIds.quran),
  AppSection(SectionIds.asma, '✨', 'أسماء الله الحسنى', Color(0xFF6C3FA3),
      icon: 'aqeedah', parent: SectionIds.aqeedah),
];

/// الأقسام الفرعية التي تُفتح من داخل القسم [parent].
List<AppSection> subSectionsOf(String parent) => [
      for (final s in subSections)
        if (s.parent == parent) s
    ];

AppSection? findSection(String id) {
  for (final s in [...appSections, ...toddlerTiles, ...subSections]) {
    if (s.id == id) return s;
  }
  return null;
}
