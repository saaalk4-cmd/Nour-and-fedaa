import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/game_report.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/domain/occasions.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/features/coloring/coloring_screens.dart';
import 'package:buraq/features/home/achievements_screen.dart';
import 'package:buraq/features/home/garden_screen.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/occasions/occasion_screens.dart';
import 'package:buraq/features/play/balloon_screen.dart';
import 'package:buraq/features/play/memory_screen.dart';
import 'package:buraq/features/play/sentence_screen.dart';
import 'package:buraq/features/play/word_screen.dart';
import 'package:buraq/features/play/word_search_screen.dart';
import 'package:buraq/features/qaida/qaida_screens.dart';
import 'package:buraq/features/ramadan/ramadan_screen.dart';
import 'package:buraq/features/recite/recite_screen.dart';
import 'package:buraq/features/review/review_today_screen.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:buraq/features/trace/trace_screens.dart';
import 'package:buraq/domain/letter_trace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/buttons_tappable.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

Child _kid(int years) => Child(
    id: 1,
    nickname: 'عبد الرحمن',
    avatar: 'star',
    birthYear: DateTime.now().year - years,
    birthMonth: 1,
    stars: 140);

/// شبكة حرف تجريبية: لا يعنينا هنا شكل الحرف بل حجم الشاشة.
TraceGrid _grid() {
  const n = 48;
  final m = List<bool>.filled(n * n, false);
  for (var j = 8; j < 40; j++) {
    for (var i = 20; i < 28; i++) {
      m[j * n + i] = true;
    }
  }
  return TraceGrid(n, m);
}

/// نص آية مكان النص الحقيقي: الشاشة لا تتغير بالمحتوى، والنص لا يُكتب باليد.
final _surah = Surah(number: 112, name: 'سورة الإخلاص', ayahs: [
  for (var i = 1; i <= 4; i++)
    Ayah(
        number: i,
        numberInSurah: i,
        text: 'نص الآية رقم $i كما في المصحف بطوله المعتاد',
        audioUrl: ''),
]);

/// شاشات الألعاب والميزات الجديدة على هاتف صغير ومع خط كبير: أي تجاوز
/// (الشريط الأصفر والأسود) يظهر استثناءً في الاختبار. خط ١.٥ = خط الهاتف
/// الكبير (١.٣) مع «خط أكبر» من ركن الوالدين (×١.١٥).
void main() {
  final occasions = [
    for (final j in jsonDecode(
            File('assets/content/occasions/occasions.json').readAsStringSync())
        as List)
      Occasion.fromJson(j as Map<String, dynamic>),
  ];
  final screens = <String, (int, Widget Function())>{
    'balloons': (6, () => const BalloonGameScreen(seed: 1)),
    'balloons toddler': (3, () => const BalloonGameScreen(seed: 1)),
    'trace letters': (6, () => const TraceLettersScreen()),
    'trace letter': (6, () => const TraceLetterScreen(index: 1)),
    'memory': (6, () => const MemoryGameScreen()),
    'words': (6, () => const WordGameScreen(seed: 1)),
    'words hard': (13, () => const WordGameScreen(seed: 1)),
    'sentences': (7, () => const SentenceGameScreen(seed: 1)),
    'sentences hard': (13, () => const SentenceGameScreen(seed: 1)),
    'word search': (9, () => const WordSearchScreen(seed: 1)),
    'word search teen': (13, () => const WordSearchScreen(seed: 1)),
    'arabic section': (
      7,
      () => const SectionScreen(sectionId: SectionIds.arabic),
    ),
    'arabic section tween': (
      10,
      () => const SectionScreen(sectionId: SectionIds.arabic),
    ),
    'arabic section teen': (
      13,
      () => const SectionScreen(sectionId: SectionIds.arabic),
    ),
    'quran section': (
      7,
      () => const SectionScreen(sectionId: SectionIds.quran),
    ),
    'quran section teen': (
      13,
      () => const SectionScreen(sectionId: SectionIds.quran),
    ),
    'prayer week': (9, () => const PrayerWeekScreen()),
    'garden': (6, () => const GardenScreen()),
    'coloring book': (6, () => const ColoringBookScreen()),
    'stories': (9, () => const StoriesScreen()),
    'achievements': (9, () => const AchievementsScreen()),
    'occasion': (9, () => const OccasionScreen(id: 'eid_fitr', preview: true)),
    'qaida': (6, () => const QaidaScreen()),
    'next ayah quiz': (12, () => const NextAyahQuizScreen(surah: 112)),
    'story reader': (6, () => const StoryScreen(storyId: 's_dove_ant')),
    'coloring page': (6, () => const ColoringPageScreen(pageId: 'mosque')),
    'ramadan': (9, () => const RamadanScreen()),
    'recite': (9, () => const ReciteSurahsScreen()),
    for (final age in [3, 6, 9, 13])
      'home $age': (age, () => homeForBand(_kid(age), const {})),
  };
  for (final (label, w, h, scale) in [
    ('small phone', 360.0, 640.0, 1.0),
    ('small phone, large text', 360.0, 640.0, 1.3),
    ('largest text', 390.0, 844.0, 1.5),
    // تابلت 7 بوصة رخيص بالعرض: أقصر شاشة يعمل عليها التطبيق.
    ('small tablet sideways', 1024.0, 552.0, 1.0),
  ]) {
    for (final e in screens.entries) {
      testWidgets('$label, ${e.key}: no overflow', (t) async {
        t.view.physicalSize = Size(w * 2, h * 2);
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final sem = label == 'small phone' ? t.ensureSemantics() : null;
        final kid = _kid(e.value.$1);
        final s = _MemSettings();
        final day = DateTime.now();
        var log = const PrayerLog();
        for (final p in Prayer.values.take(3)) {
          log = log.toggle(day, p);
        }
        s.data[PrayerLog.key(kid.id)] = log.encode();
        s.data[GardenWorld.key(kid.id)] = const GardenWorld(items: [
          PlacedItem('palm', 0.17, 0.52),
          PlacedItem('fountain', 0.5, 0.64),
          PlacedItem('roses', 0.68, 0.84),
        ]).encode();
        final router = GoRouter(
            routes: [GoRoute(path: '/', builder: (_, __) => e.value.$2())]);
        await t.pumpWidget(ProviderScope(
          overrides: [
            selectedChildProvider.overrideWith((_) async => kid),
            selectedChildIdProvider.overrideWith((_) => kid.id),
            settingsRepositoryProvider.overrideWithValue(s),
            glyphShapeProvider.overrideWith(
                (ref, letter) async => GlyphShape.withGrid(letter, _grid())),
            allOccasionsProvider.overrideWith((_) async => occasions),
            surahProvider.overrideWith((_, __) async => _surah),
            dueReviewProvider.overrideWith((_) async => const []),
            achievementsProvider.overrideWith((_) async => const Achievements(
                stars: 240,
                streak: 12,
                surahs: [
                  'سورة الإخلاص',
                  'سورة الكوثر',
                  'سورة العصر',
                  'سورة الشرح'
                ],
                hadiths: ['أدب العطاس', 'الكلمتان'],
                units: ['أنا مسلم'],
                otherLessons: 17,
                earned: {'first_lesson', 'five_lessons', 'first_session'},
                games: [
                  GameStat(
                      id: 'qaida',
                      emoji: '📘',
                      title: 'القاعدة: أقرأ خطوة بخطوة',
                      where: '',
                      played: true,
                      done: 1,
                      total: 3),
                  GameStat(
                      id: 'wordsearch',
                      emoji: '🔎',
                      title: 'الكلمات المخفية',
                      where: '',
                      played: true,
                      levels: [3, 2, 1]),
                  GameStat(
                      id: 'memory',
                      emoji: '🌻',
                      title: 'لعبة الذاكرة',
                      where: '',
                      played: true,
                      levels: [3, 0, 0]),
                ])),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            routerConfig: router,
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: PhoneWidth(child: child!)),
            ),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(t.takeException(), isNull);
        if (sem != null) {
          // وكل ما يُقرأ «زرًا» يقبل النقر من قارئ الشاشة.
          await expectLater(t, meetsGuideline(buttonsTappableGuideline));
          sem.dispose();
        }
      });
    }
  }
}
