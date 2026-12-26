import 'dart:io';

import 'package:buraq/data/providers.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/balloon_game.dart';
import 'package:buraq/domain/coloring.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/domain/letter_trace.dart';
import 'package:buraq/domain/memory_game.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/domain/occasions.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:buraq/domain/ramadan.dart';
import 'package:buraq/domain/sentence_builder.dart';
import 'package:buraq/domain/story_shelf.dart';
import 'package:buraq/domain/tadabbur.dart';
import 'package:buraq/domain/word_builder.dart';
import 'package:buraq/domain/word_search.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/qaida/qaida_screens.dart' show qaidaKey;
import 'package:buraq/features/teen/goal_journal_screens.dart';

import 'whole_app.dart';

/// شهور في التطبيق: دروس [level] وشاراتها، والسور مختومة، وكل يوم له وقته
/// وصلواته، والحديقة عامرة، وأسئلة وصلها رد، ونجوم الألعاب كلها، وتلاوته مسجّلة.
Future<void> monthsOfUse(CourseLevel level) async {
  final now = DateTime.now(), today = PrayerClock.now();
  await app.read(childRepositoryProvider).setCourseLevel(child, level);
  final ids = await app.read(lessonRepositoryProvider).idsOf(level.band);
  for (final (i, id) in ids.indexed) {
    await app.read(progressRepositoryProvider).complete(
        childId: child,
        lessonId: id,
        stars: 3,
        mistakes: i % 3,
        now: now.subtract(Duration(days: i ~/ 4 % 150, hours: 1)));
  }
  await app.read(badgeRepositoryProvider).evaluate(child);
  final hifz = app.read(hifzRepositoryProvider);
  final surahs = (await hifz.index()).order;
  await hifz.practiced(child, surahs);
  for (final n in surahs) {
    await hifz.seal(child, n);
  }
  for (var d = 0; d < 7; d++) {
    await UsageRepository()
        .add(child, 900 * (d + 1), now: now.subtract(Duration(days: d)));
  }
  var prayers = const PrayerLog();
  for (final (i, day) in PrayerLog.week(today).indexed) {
    for (final p in Prayer.values.skip(i % 4)) {
      prayers = prayers.toggle(day, p);
    }
  }
  var garden = const GardenWorld();
  for (final item in gardenShop) {
    garden = garden.buy(item, 3000);
  }
  final voice = app.read(recitationStoreProvider);
  for (var ayah = 1; ayah <= 4; ayah++) {
    await File(await voice.pathFor(child, 112, ayah)).writeAsBytes([1]);
    await voice.rate(child, 112, ayah, 3);
  }
  const question = 'لماذا نصوم رمضان؟ وكيف أشرح ذلك لصديقي؟';
  final settings = app.read(settingsRepositoryProvider);
  await settings.setListeningMinutes(45);
  for (final MapEntry(:key, value: saved) in {
    PrayerLog.key(child): prayers.encode(),
    GardenWorld.key(child): garden.encode(),
    StoryShelf.key(child): StoryShelf([
      for (final s in await app.read(storyRepositoryProvider).all()) s.id
    ]).encode(),
    QuestionBox.key(child): const QuestionBox([])
        .ask(question, now.subtract(const Duration(days: 2)))
        .ask(question, now.subtract(const Duration(days: 1)))
        .ask(question, now)
        .reply(0, 'سؤال جميل! نتكلم عنه الليلة بعد العشاء إن شاء الله.')
        .talkedAbout(1)
        .encode(),
    goalKey(child):
        MonthlyGoal(kind: GoalKind.lessons, target: 20, month: monthKey(today))
            .encode(),
    tadabburKey(child): const TadabburNotebook([])
        .add(TadabburEntry(
            surah: 112,
            surahTitle: 'الإخلاص',
            date: today,
            understood: question,
            act: question))
        .encode(),
    TraceBook.key(child):
        TraceBook({for (final l in arabicLetters) l: 3}).encode(),
    BalloonBook.key(child):
        BalloonBook({for (final l in BalloonLevel.values) l: 3}).encode(),
    MemoryBook.key(child):
        MemoryBook({for (final l in MemoryLevel.values) l: 3}).encode(),
    WordBook.key(child):
        WordBook({for (final l in WordLevel.values) l: 3}).encode(),
    SentenceBook.key(child):
        SentenceBook({for (final l in SentenceLevel.values) l: 3}).encode(),
    WordSearchBook.key(child):
        WordSearchBook({for (final l in SearchLevel.values) l: 3}).encode(),
    qaidaKey(child):
        QaidaProgress({for (final s in QaidaStage.values) s: 1}).encode(),
    ColoringBook.key(child): const ColoringBook()
        .withPage('mosque', const PageFills(fills: {1: 2, 2: 3}, done: true))
        .encode(),
    OccasionLog.key(child): const OccasionLog({'eid_fitr_1448': 3}).encode(),
    'ramadan_log_${child}_1448': RamadanLog(deeds: {
      for (var day = 1; day < 12; day++) day: RamadanDeed.values.toSet()
    }, fasts: {
      for (var day = 1; day < 12; day++) day: RamadanFast.full
    }).toJson(),
  }.entries) {
    await settings.write(key, saved);
  }
}
