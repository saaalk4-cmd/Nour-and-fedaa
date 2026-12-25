import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/domain/story_shelf.dart';
import 'package:buraq/domain/tadabbur.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';

import 'whole_app.dart';

/// شهور في التطبيق: دروس [level] وشاراتها، والسور مختومة، وكل يوم له وقته
/// وصلواته، والحديقة عامرة، وأسئلة وصلها رد.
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
  const question = 'لماذا نصوم رمضان؟ وكيف أشرح ذلك لصديقي؟';
  final settings = app.read(settingsRepositoryProvider);
  for (final MapEntry(:key, value: saved) in {
    PrayerLog.key(child): prayers.encode(),
    GardenWorld.key(child): garden.encode(),
    StoryShelf.key(child): StoryShelf([
      for (final s in await app.read(storyRepositoryProvider).all()) s.id
    ]).encode(),
    QuestionBox.key(child): const QuestionBox([])
        .ask(question, now)
        .ask(question, now)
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
  }.entries) {
    await settings.write(key, saved);
  }
}
