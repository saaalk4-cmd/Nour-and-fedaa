import 'package:flutter/material.dart';

import '../../data/repositories/settings_repository.dart';

class AppSection {
  const AppSection(
    this.id,
    this.emoji,
    this.title,
    this.color, {
    this.soon = false,
    this.icon,
  });

  final String id;
  final String emoji;
  final String title;
  final Color color;

  /// قسم يُبنى في مرحلة لاحقة (يظهر مقفولًا).
  final bool soon;

  /// اسم أيقونة مجسّمة في assets/brand/icons (بدل الإيموجي) إن وُجدت.
  final String? icon;

  String? get iconAsset => icon == null ? null : 'assets/brand/icons/$icon.png';
}

/// أقسام المحتوى (الفئات الأكبر من البراعم).
const appSections = <AppSection>[
  AppSection(SectionIds.quran, '📖', 'قرآني', Color(0xFF1F3A5F), icon: 'quran'),
  AppSection(SectionIds.prayer, '🕌', 'صلاتي', Color(0xFFCC6E4C),
      icon: 'prayer'),
  AppSection(
      SectionIds.aqeedah, '🌙', 'ما لا يسع الطفل جهله', Color(0xFF4E7D6B),
      icon: 'aqeedah'),
  AppSection(SectionIds.arabic, 'ع', 'عربيتي', Color(0xFF3F5F9E),
      icon: 'arabic'),
  AppSection(SectionIds.adhkar, '🤲', 'أذكاري', Color(0xFF7A6BB0),
      icon: 'adhkar'),
  AppSection(SectionIds.akhlaq, '🌿', 'أخلاقي', Color(0xFF5F8F4E),
      icon: 'akhlaq'),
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

AppSection? findSection(String id) {
  for (final s in [...appSections, ...toddlerTiles]) {
    if (s.id == id) return s;
  }
  return null;
}
