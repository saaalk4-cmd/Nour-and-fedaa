import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:screen_pin/screen_pin.dart';

import '../core/widgets/day_watch.dart';
import 'db/app_database.dart';
import 'models/child.dart';
import 'models/parent_account.dart';
import 'repositories/account_repository.dart';
import 'repositories/report_repository.dart';
import 'notifications/reminder_scheduler.dart';
import 'notifications/reminder_service.dart';
import '../domain/reminders.dart';
import '../domain/family_challenge.dart';
import '../domain/age_band.dart';
import '../domain/content_pause.dart';
import '../domain/lesson.dart';
import 'repositories/badge_repository.dart';
import 'repositories/child_repository.dart';
import 'repositories/content_pause_repository.dart';
import 'repositories/lesson_repository.dart';
import 'repositories/placement_repository.dart';
import 'repositories/progress_repository.dart';
import 'repositories/review_repository.dart';
import 'repositories/session_repository.dart';
import 'repositories/settings_repository.dart';
import '../domain/course_level.dart';
import '../domain/course_session.dart';
import 'repositories/usage_repository.dart';
import '../domain/hadith.dart';
import '../domain/halfway.dart';
import '../domain/hifz_sky.dart';
import '../domain/listening.dart';
import 'quran/ayah_audio_cache.dart';
import 'quran/quran_player.dart';
import 'quran/quran_source.dart';
import 'quran/sqlite_quran_cache.dart';
import 'repositories/hadith_repository.dart';
import 'repositories/hifz_repository.dart';
import 'repositories/occasion_repository.dart';
import 'repositories/story_repository.dart';
import '../domain/occasions.dart';
import '../domain/parent_questions.dart';
import '../domain/spaced_review.dart';
import '../domain/story.dart';
import '../domain/story_shelf.dart';
import 'sync/cloud_store.dart';
import 'sync/sync_service.dart';

/// ما تنتظره شاشة ويُنسى حين تُغلق. وما بدأ حسابه يتمّ ولو غادرها الطفل قبله: لو
/// أُهمل في منتصفه ثم راقب شيئًا لبقي في الذاكرة، ولأسقط الحساب الذي حلّ محله،
/// فتقف الشاشة على ما فيها.
AutoDisposeFutureProvider<T> screenData<T>(
        Future<T> Function(AutoDisposeFutureProviderRef<T> ref) load) =>
    FutureProvider.autoDispose(
        (ref) => load(ref).whenComplete(ref.keepAlive().close));

/// [screenData] لطفل بعينه، أو سورة، أو قسم.
AutoDisposeFutureProviderFamily<T, Of> screenDataFor<T, Of>(
        Future<T> Function(AutoDisposeFutureProviderRef<T> ref, Of of) load) =>
    FutureProvider.autoDispose
        .family((ref, of) => load(ref, of).whenComplete(ref.keepAlive().close));

/// التطبيق نفسه لا الشاشة، يؤخذ قبل انتظار حفظ أو شبكة لما يُكمَل بعده: `ref`
/// الشاشة المغلقة يرمي خطأ، فيضيع ما بقي.
extension AppOfScreen on WidgetRef {
  ProviderContainer get app =>
      ProviderScope.containerOf(context, listen: false);
}

extension ReadAgain on ProviderContainer {
  /// كل ما تعذّرت قراءته يُقرأ من جديد: ما تعرضه الصفحة، وما يعتمد عليه.
  void readAgain() {
    for (final e in getAllProviderElements().toList()) {
      if (read(e.origin) case AsyncValue(hasError: true)) invalidate(e.origin);
    }
  }
}

final childRepositoryProvider = Provider((_) => ChildRepository());
final settingsRepositoryProvider = Provider((_) => SettingsRepository());
final lessonRepositoryProvider = Provider((_) => LessonRepository());
final placementRepositoryProvider = Provider(
    (ref) => PlacementRepository(lessons: ref.watch(lessonRepositoryProvider)));
final badgeRepositoryProvider = Provider((_) => BadgeRepository());
final progressRepositoryProvider = Provider((_) => ProgressRepository());

final lessonProvider = FutureProvider.family<Lesson, String>(
  (ref, id) => ref.watch(lessonRepositoryProvider).byId(id),
);

/// هل نجحت تهيئة Firebase عند الإقلاع؟ (يُضبط في main).
final firebaseReadyProvider = Provider<bool>((_) => false);

final accountRepositoryProvider = Provider<AccountRepository>((ref) =>
    ref.watch(firebaseReadyProvider)
        ? FirebaseAccountRepository()
        : LocalAccountRepository(ref.watch(settingsRepositoryProvider)));

final accountProvider = FutureProvider<ParentAccount?>(
  (ref) => ref.watch(accountRepositoryProvider).current(),
);

final childrenProvider = FutureProvider<List<Child>>((ref) {
  ref.eachNews();
  return ref.watch(childRepositoryProvider).all();
});

/// الطفل المختار حاليًا (null = لم يُختر بعد).
final selectedChildIdProvider = StateProvider<int?>((_) => null);

/// بيانات الطفل المختار. تتجدد كل يوم، ومعها كل ما يُحسب له: عمره وفئته، ومراجعته،
/// ومناسبة اليوم.
final selectedChildProvider = FutureProvider<Child?>((ref) async {
  ref
    ..eachDay()
    ..eachNews();
  final id = ref.watch(selectedChildIdProvider);
  if (id == null) return null;
  return ref.watch(childRepositoryProvider).byId(id);
});

/// الطفل المختار، وما حُفظ له في الإعدادات باسم [key]، معًا: تفتح اللعبة على نجومه
/// لا على نجوم فارغة تمتلئ بعد لحظة.
final savedForChildProvider =
    screenDataFor<(Child?, String?), String Function(int childId)>(
        (ref, key) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return (null, null);
  final settings = ref.watch(settingsRepositoryProvider);
  return (child, await settings.read(key(child.id)));
});

/// بعد كم دقيقة يتوقف «ركن الاستماع» وحده: آخر ما اختير.
final listeningMinutesProvider = screenData<int>(
    (ref) => ref.watch(settingsRepositoryProvider).listeningMinutes());

final screenPinProvider = Provider<ScreenPin>((_) => AndroidScreenPin());

/// يُقال لولي الأمر حين يشارك شيئًا أو يفتح رابطًا والهاتف مع الطفل: أندرويد لا يفتح
/// حينها تطبيقًا آخر، ولا يقول لماذا.
const takeItBackFirst = 'استعِد الهاتف من طفلك أولًا، من لوحة ولي الأمر';

Future<bool> isWithTheChild(ProviderContainer app) async {
  try {
    return await app.read(screenPinProvider).pinned();
  } on Exception {
    return false;
  }
}

/// هل «براق» وحده على الشاشة الآن؟ أندرويد لا يخبر التطبيق، فيُسأل ما دامت الصفحة
/// مفتوحة.
final aloneOnScreenProvider = StreamProvider.autoDispose<bool>((ref) async* {
  final phone = ref.watch(screenPinProvider);
  yield await phone.pinned();
  yield* Stream.periodic(const Duration(milliseconds: 500))
      .asyncMap((_) => phone.pinned());
});

/// هل بقي على الهاتف مكان يُحفظ فيه ما يفعله الأطفال؟
final hasRoomProvider =
    screenData<bool>((ref) => ref.watch(settingsRepositoryProvider).hasRoom());

final sectionStatesProvider = FutureProvider<Map<String, bool>>((ref) {
  ref.eachNews();
  return ref.watch(settingsRepositoryProvider).sectionStates();
});

final contentPauseRepositoryProvider = Provider(
    (ref) => ContentPauseRepository(ref.watch(settingsRepositoryProvider)));

/// ما أوقفه فريق براق مؤقتًا (آخر نسخة على الهاتف). يُحدَّث عند فتح الرئيسية.
final contentPauseProvider = FutureProvider<ContentPause>(
    (ref) => ref.watch(contentPauseRepositoryProvider).cached());

/// المعرّفات الموقوفة، بلا انتظار: فاضية لحد ما تتقري النسخة المحفوظة.
/// (لا تتغير إلا لو اتغيّر الموقوف فعلًا، فلا تعيد بناء ما يعتمد عليها بلا داعٍ.)
final pausedLessonsProvider = Provider<Set<String>>((ref) => ref.watch(
    contentPauseProvider.select((a) => a.valueOrNull?.lessons ?? const {})));
final pausedStoriesProvider = Provider<Set<String>>((ref) => ref.watch(
    contentPauseProvider.select((a) => a.valueOrNull?.stories ?? const {})));
final pausedSectionsProvider = Provider<Set<String>>((ref) => ref.watch(
    contentPauseProvider.select((a) => a.valueOrNull?.sections ?? const {})));
final pausedOccasionsProvider = Provider<Set<String>>((ref) => ref.watch(
    contentPauseProvider.select((a) => a.valueOrNull?.occasions ?? const {})));

/// الأقسام كما يراها الطفل: ما تركه ولي الأمر ظاهرًا، ناقص ما أوقفه فريق براق.
final activeSectionStatesProvider =
    FutureProvider<Map<String, bool>>((ref) async {
  final states = await ref.watch(sectionStatesProvider.future);
  final paused = ref.watch(pausedSectionsProvider);
  return {
    for (final e in states.entries) e.key: e.value && !paused.contains(e.key)
  };
});

/// بيانات الطفل أثناء رحلة التسجيل.
final childDraftProvider = StateProvider<ChildDraft>((_) => const ChildDraft());

final usageRepositoryProvider = Provider((_) => UsageRepository());

final dailyLimitProvider = FutureProvider<int>((ref) {
  ref.eachNews();
  return ref.watch(settingsRepositoryProvider).dailyLimitMinutes();
});

/// ثواني استخدام الطفل المختار اليوم (يحدّثها UsageTracker).
final todaySecondsProvider = StateProvider<int>((_) => 0);

/// يوقف عدّ وقت الطفل ما دام أحد ممسكًا به (ولي الأمر في لوحته مثلًا).
///
/// كائن عادي لا حالة مراقَبة: اللوحة تتركه والشاشة التالية تُبنى، وتغيير حالة
/// مراقَبة في تلك اللحظة خطأ.
class UsagePause {
  int _holders = 0;

  bool get active => _holders > 0;
  void hold() => _holders++;
  void release() => _holders--;
}

final usagePauseProvider = Provider((_) => UsagePause());

/// هل بلغ الطفل المختار حده اليومي؟
final limitReachedProvider = Provider<bool>((ref) {
  final limit = ref.watch(dailyLimitProvider).valueOrNull ?? 0;
  if (limit <= 0) return false;
  return ref.watch(todaySecondsProvider) >= limit * 60;
});

/// دروس قسم معيّن للفئة المحددة.
final sectionLessonsProvider =
    screenDataFor<List<Lesson>, ({String section, AgeBand band})>(
  (ref, k) async {
    final paused = ref.watch(pausedLessonsProvider);
    return [
      for (final l in await ref
          .watch(lessonRepositoryProvider)
          .bySection(k.section, k.band))
        if (!paused.contains(l.id)) l
    ];
  },
);

final reviewRepositoryProvider = Provider((_) => ReviewRepository());

/// ما بقي من مراجعة اليوم لطفل بعينه: عدد يناسب عمره، ولو تراكم أكثر منه.
Future<List<String>> reviewsToday(Ref ref, Child child) async {
  final reviews = ref.watch(reviewRepositoryProvider);
  final paused = ref.watch(pausedLessonsProvider);
  final surahs = await ref.watch(hifzRepositoryProvider).index();
  return reviews.today(child.id,
      limit: dailyReviews(child.band()), skip: paused, surahOf: surahs.of);
}

/// ما بقي من مراجعة اليوم للطفل المختار.
final dueReviewProvider = screenData<List<String>>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return const [];
  return reviewsToday(ref, child);
});

/// أسئلة المراهق لولي أمره وردودها، على هذا الهاتف فقط.
final questionBoxProvider = screenDataFor<QuestionBox, int>(
    (ref, childId) async => QuestionBox.decode(await ref
        .watch(settingsRepositoryProvider)
        .read(QuestionBox.key(childId))));

/// يغيّر صندوق الأسئلة ويحفظه، ولو أُغلقت الشاشة أثناء الحفظ.
Future<void> changeQuestions(ProviderContainer phone, int childId,
    QuestionBox Function(QuestionBox) change) async {
  final settings = phone.read(settingsRepositoryProvider);
  final key = QuestionBox.key(childId);
  final box = QuestionBox.decode(await settings.read(key));
  await settings.write(key, change(box).encode());
  phone.invalidate(questionBoxProvider(childId));
}

final hifzRepositoryProvider = Provider((_) => HifzRepository());

/// سور الفئة بترتيب الحفظ: الفاتحة وجزء عمّ لمن بلغ الخامسة، وسور الدروس وحدها
/// للبراعم.
final bandSurahsProvider =
    FutureProvider.family<List<int>, AgeBand>((ref, band) async {
  final index = await ref.watch(hifzRepositoryProvider).index();
  if (band != AgeBand.buraem) return index.order;
  final lessons = await ref.watch(lessonRepositoryProvider).idsOf(band);
  final theirs = {
    for (final e in index.lessons.entries)
      if (lessons.contains(e.key)) ...e.value
  };
  return index.order.where(theirs.contains).toList();
});

/// «سماء حفظي» لطفل بعينه: نور كل سورة وختمها، وما يُراجَع منها اليوم.
final hifzSkyProvider = screenDataFor<HifzSky, int>((ref, childId) async {
  ref
    ..eachDay()
    ..eachNews();
  final child = await ref.watch(childRepositoryProvider).byId(childId);
  CourseSession? today;
  if (child != null) {
    final all = await ref.watch(sessionRepositoryProvider).forChild(child);
    today = pickTodaySession(all, {
      for (final (id, _)
          in await ref.watch(progressRepositoryProvider).completed(childId))
        id
    });
  }
  return ref.watch(hifzRepositoryProvider).sky(
        childId,
        due: child == null ? const [] : await reviewsToday(ref, child),
        today: today?.lessons ?? const [],
      );
});

/// يسجّل أن الطفل المختار تدرّب اليوم على هذه السور، فيزيد نور فوانيسها حين
/// يعود إلى السماء. [parts]: ما أتمّه من مقاطع السورة الطويلة.
Future<void> logHifzPractice(ProviderContainer box, List<int> surahs,
    {Iterable<int> parts = const []}) async {
  final childId = box.read(selectedChildIdProvider);
  if (childId == null || surahs.isEmpty) return;
  try {
    await box
        .read(hifzRepositoryProvider)
        .practiced(childId, surahs, parts: parts);
  } catch (_) {/* لا يوقف التسجيل الطفلَ عن سورته */}
}

/// يحفظ أين توقف الطفل المختار في [what]، فإن خرج منه أكمل من هنا. وnull: أكمله.
Future<void> keepPlace(ProviderContainer app, String what, Stop? at) async {
  final childId = app.read(selectedChildIdProvider);
  if (childId == null) return;
  final settings = app.read(settingsRepositoryProvider);
  final key = Halfway.key(childId);
  try {
    final kept = Halfway.decode(await settings.read(key), DateTime.now());
    if (at == null && kept.of(what) == null) return;
    await AppDatabase.quietly(
        () => settings.write(key, kept.put(what, at).encode()));
    // من يعود والصفحة ما زالت تُغلق يجد موضعه الجديد.
    app.invalidate(savedForChildProvider(Halfway.key));
  } on DatabaseException {/* هاتف ممتلئ: إن خرج بدأ من الأول */}
}

final cloudStoreProvider = Provider<CloudStore>((_) => FirestoreCloudStore());

/// خدمة المزامنة للحساب الحقيقي الحالي، أو null (وضع محلي / لم يُسجَّل الدخول).
final syncServiceProvider = Provider<SyncService?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  final acc = ref.watch(accountProvider).valueOrNull;
  if (acc == null || acc.uid == null) return null;
  return SyncService(uid: acc.uid!, store: ref.watch(cloudStoreProvider));
});

/// يزيد كلما وصل من السحابة جديد: ما فعلته الأسرة على هاتف آخر.
final familyNewsProvider = StateProvider((_) => 0);

extension EachNews on Ref {
  /// لما يُقرأ من بيانات الأسرة: يُعاد حسابه كلما وصل منها جديد، ويبقى ما قبله حتى يصل.
  void eachNews() => listen(familyNewsProvider, (_, __) => invalidateSelf());
}

/// يجلب ما فعلته الأسرة على هواتفها الأخرى، ثم يرفع ما على هذا الهاتف وليس في
/// السحابة: حين يُفتح التطبيق، وحين يعود إليه أحد بعد مدة. ولا ينتظره من يتعلّم. هل
/// أجابت السحابة؟ إن لم تُجب بقي ما على الهاتف، وتُسأل حين يعود إليه أحد.
final familySyncProvider = FutureProvider<bool>((ref) async {
  ref.eachDay();
  final sync = ref.watch(syncServiceProvider);
  if (sync == null) return false;
  final phone = AppLifecycleListener(onShow: () {
    if (sync.isStale) ref.invalidateSelf();
  });
  ref.onDispose(phone.dispose);
  try {
    if (await AppDatabase.quietly(sync.pull)) {
      ref.read(familyNewsProvider.notifier).state++;
    }
  } catch (_) {
    return false;
  }
  SyncService.quietly(sync.pushAll);
  return true;
});

final quranSourceProvider = Provider<QuranSource>((_) => CachingQuranSource(
    remote: AlQuranCloudSource(), cache: SqliteQuranCache()));

final ayahAudioCacheProvider = Provider((_) => AyahAudioCache());

/// يزيد كلما انقطعت تلاوة لأن صوتها تعذّر، فيقولها [RecitationNotice].
final recitationFailedProvider = StateProvider((_) => 0);

final quranPlayerProvider = Provider<QuranPlayer>((ref) {
  final p = AudioQuranPlayer(
      cache: ref.watch(ayahAudioCacheProvider),
      onFailed: () => ref.read(recitationFailedProvider.notifier).state++);
  ref.onDispose(p.stop);
  return p;
});

final surahProvider = FutureProvider.family<Surah, int>(
  (ref, n) => ref.watch(quranSourceProvider).surah(n),
);

final hadithRepositoryProvider = Provider((_) => HadithRepository());

final storyRepositoryProvider = Provider((_) => StoryRepository());

/// القصص المعتمدة للفئة فقط: المسودات لا تصل للأطفال.
final storiesProvider = screenDataFor<List<Story>, AgeBand>(
  (ref, band) async {
    final paused = ref.watch(pausedStoriesProvider);
    return [
      for (final s in await ref.watch(storyRepositoryProvider).all())
        if (s.visibleFor(band) && !paused.contains(s.id)) s,
    ];
  },
);

/// ما يجده الطفل المختار في «ركن الاستماع». إن أخفى الأهل «قرآني» بقيت له القصص.
final listeningShelfProvider = screenData<ListeningShelf>(
  (ref) async {
    final child = await ref.watch(selectedChildProvider.future);
    if (child == null) return const ListeningShelf();
    final band = child.band();
    final sections = await ref.watch(activeSectionStatesProvider.future);
    // رئيسية البراعم لا تتبع إخفاء الأقسام.
    final quran =
        band == AgeBand.buraem || (sections[SectionIds.quran] ?? true);
    final sky = await ref.watch(hifzSkyProvider(child.id).future);
    return ListeningShelf(
      surahs: [
        if (quran)
          for (final n in await ref.watch(bandSurahsProvider(band).future))
            SurahPiece(n, sky.bySurah(n)!.name),
      ],
      stories: [
        for (final s in await ref.watch(storiesProvider(band).future))
          if (s.narrated) StoryPiece(s),
      ],
      today: sky.current,
    );
  },
);

/// القصص التي أتمّها الطفل (للعلامة على غلافها وتقرير ولي الأمر).
final storyShelfProvider = screenDataFor<StoryShelf, int>(
  (ref, childId) async => StoryShelf.decode(await ref
      .watch(settingsRepositoryProvider)
      .read(StoryShelf.key(childId))),
);

/// كل القصص مع المسودات، لمعاينة المراجع.
final allStoriesProvider = screenData<List<Story>>(
  (ref) => ref.watch(storyRepositoryProvider).all(),
);

final storyProvider = screenDataFor<Story, String>(
  (ref, id) => ref.watch(storyRepositoryProvider).byId(id),
);

final occasionRepositoryProvider = Provider((_) => OccasionRepository());

/// تعديل الأهل للتاريخ الهجري (يوم قبل أو بعد تقويم أم القرى).
final hijriOffsetProvider = FutureProvider<int>((ref) async =>
    OccasionCalendar.parseOffset(await ref
        .watch(settingsRepositoryProvider)
        .read(OccasionCalendar.settingKey)));

/// كل المناسبات مع المسودات؛ الأطفال يرون المعتمد فقط (occasion_screens.dart).
final allOccasionsProvider = FutureProvider<List<Occasion>>(
  (ref) => ref.watch(occasionRepositoryProvider).all(),
);

final hadithProvider = FutureProvider.family<Hadith, String>(
  (ref, id) => ref.watch(hadithRepositoryProvider).byId(id),
);

/// المنهج من غير الدروس الموقوفة مؤقتًا (فلا يقف الطفل عند درس موقوف).
final sessionRepositoryProvider = Provider(
    (ref) => SessionRepository(paused: ref.watch(pausedLessonsProvider)));

/// حصة اليوم للطفل المختار مع الدروس التي أتمّها (null = لا منهج لفئته بعد).
final todaySessionProvider =
    screenData<({CourseSession session, Set<String> done, int total})?>(
        (ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return null;
  final all = await ref.watch(sessionRepositoryProvider).forChild(child);
  final done = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  final today = pickTodaySession(all, done);
  if (today == null) return null;
  return (session: today, done: done, total: all.length);
});

/// أتمّ الطفل آخر مستوى في المنهج، فلا حصة جديدة بعده.
final courseDoneProvider = screenData<bool>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null || child.course().next != null) return false;
  final all = await ref.watch(sessionRepositoryProvider).forChild(child);
  final done = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  return all.isNotEmpty && all.every((s) => s.isDone(done));
});

/// الطفل خلّص كل حصص مستواه، والمستوى اللي بعده جاهز (null = لسه).
final levelUpProvider =
    screenData<({Child child, CourseLevel from, CourseLevel to})?>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return null;
  final repo = ref.watch(sessionRepositoryProvider);
  final from = child.course();
  final to = from.next;
  if (to == null) return null;
  final all = await repo.forLevel(from);
  if (all.isEmpty) return null;
  final done = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  if (!all.every((s) => s.isDone(done))) return null;
  if ((await repo.forLevel(to)).isEmpty) return null;
  return (child: child, from: from, to: to);
});

/// حصة بعينها برقمها.
final sessionByNumberProvider = screenDataFor<
    ({
      CourseSession session,
      Set<String> done,
      int total,
      bool textFree,
      bool unitDone,
    })?,
    int>((ref, n) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return null;
  final all = await ref.watch(sessionRepositoryProvider).forChild(child);
  if (n < 1 || n > all.length) return null;
  final done = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  return (
    session: all[n - 1],
    done: done,
    total: all.length,
    textFree: child.band() == AgeBand.buraem,
    // الوحدة كلها مكتملة وهذه آخر حصصها: لحظة احتفال أكبر.
    unitDone: all
            .where((x) => x.unit == all[n - 1].unit)
            .every((x) => x.isDone(done)) &&
        (n == all.length || all[n].unit != all[n - 1].unit),
  );
});

/// منهج الفئة كاملًا للطفل المختار مع ما أتمّه (لخريطة المنهج).
final courseMapProvider =
    screenData<({List<CourseSession> all, Set<String> done})?>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return null;
  final all = await ref.watch(sessionRepositoryProvider).forChild(child);
  if (all.isEmpty) return null;
  final done = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  return (all: all, done: done);
});

final reminderSchedulerProvider =
    Provider<ReminderScheduler>((_) => defaultReminderScheduler());

final reminderServiceProvider = Provider((ref) => ReminderService(
      scheduler: ref.watch(reminderSchedulerProvider),
      settings: ref.watch(settingsRepositoryProvider),
      children: ref.watch(childRepositoryProvider),
      progress: ref.watch(progressRepositoryProvider),
      sessions: ref.watch(sessionRepositoryProvider),
    ));

final reminderSettingsProvider = FutureProvider<ReminderSettings>(
    (ref) => ref.watch(settingsRepositoryProvider).reminderSettings());

/// إعادة جدولة التذكيرات عند فتح التطبيق، وكل يوم وهو مفتوح (تُقرأ في الرئيسية)، ومع
/// ما تعلّمه الأطفال على هاتف آخر.
final reminderBootProvider = FutureProvider<void>((ref) async {
  ref
    ..eachDay()
    ..eachNews();
  await ref.read(reminderServiceProvider).refresh();
});

/// تحدّي الأسرة لهذا الأسبوع (null = لا أطفال).
final familyChallengeProvider = screenData<FamilyChallenge?>((ref) async {
  ref
    ..eachDay()
    ..eachNews();
  final kids = await ref.watch(childRepositoryProvider).all();
  if (kids.isEmpty) return null;
  final since = weekStart(DateTime.now());
  var done = 0;
  for (final c in kids) {
    final course = await ref.watch(sessionRepositoryProvider).forChild(c);
    final at = <String, DateTime>{
      for (final (id, t)
          in await ref.watch(progressRepositoryProvider).completed(c.id))
        if (t != null) id: t,
    };
    done += sessionsFinishedSince(course, at, since);
  }
  return FamilyChallenge(
      done: done,
      goal: kids.length * sessionsPerChildPerWeek,
      kids: kids.length);
});

final reportRepositoryProvider = Provider((_) => ReportRepository());

/// إصدار النسخة التي على الهاتف، وآخره رقم بنائها على GitHub. ولا قيمة له إن لم
/// يقله الهاتف.
final appVersionProvider = FutureProvider<String?>((_) async {
  try {
    return (await PackageInfo.fromPlatform()).version;
  } catch (_) {
    return null;
  }
});

/// يرسل بلاغات الأخطاء المعلّقة إن توفر الحساب (عند الفتح وبعد كل بلاغ).
Future<void> flushReports(Ref ref) async {
  final sync = ref.read(syncServiceProvider);
  if (sync == null) return;
  try {
    await AppDatabase.quietly(
        () => ref.read(reportRepositoryProvider).flush(sync.store, sync.uid));
  } catch (_) {/* يُعاد عند الفتح التالي */}
}

final reportsBootProvider = FutureProvider<void>((ref) {
  ref.eachDay();
  return flushReports(ref);
});

/// يجلب content/flags عند فتح الرئيسية وكل يوم، ويحدّث الموقوف لو اتغيّر.
/// صامت: بلا إنترنت أو بلا حساب يبقى آخر ما وصل.
Future<void> refreshContentPause(Ref ref) async {
  final sync = ref.read(syncServiceProvider);
  if (sync == null) return;
  try {
    final before = await ref.read(contentPauseProvider.future);
    final now = await AppDatabase.quietly(
            () => ref.read(contentPauseRepositoryProvider).refresh(sync.store))
        .timeout(const Duration(seconds: 8));
    if (now.key != before.key) ref.invalidate(contentPauseProvider);
  } catch (_) {/* يُعاد عند الفتح التالي */}
}

final contentPauseBootProvider = FutureProvider<void>((ref) {
  ref.eachDay();
  return refreshContentPause(ref);
});

/// يحفظ نص وتلاوة سور حصة اليوم والتالية على الهاتف (عند فتح الرئيسية وكل يوم)،
/// ثم نص سور «سماء حفظي» كلها مرة واحدة. صامت: أي فشل يُترك للمرة القادمة.
final offlinePrefetchProvider = FutureProvider<int>((ref) async {
  ref.eachDay();
  try {
    final child = await ref.read(selectedChildProvider.future);
    if (child == null) return 0;
    final got = await _keepSessionSurahs(ref, child);
    if (child.band() != AgeBand.buraem) await _keepHifzText(ref);
    return got;
  } catch (_) {
    return 0;
  }
});

Future<int> _keepSessionSurahs(Ref ref, Child child) async {
  final all = await ref.read(sessionRepositoryProvider).forChild(child);
  final done = {
    for (final (id, _)
        in await ref.read(progressRepositoryProvider).completed(child.id))
      id
  };
  final today = pickTodaySession(all, done);
  if (today == null) return 0;
  final sessions = [today, if (today.n < all.length) all[today.n]];
  final surahs = <int>{};
  for (final s in sessions) {
    for (final id in s.lessons) {
      try {
        final l = await ref.read(lessonRepositoryProvider).byId(id);
        for (final st in l.steps) {
          if (st.type == StepType.surah && st.surah > 0) surahs.add(st.surah);
        }
      } catch (_) {}
    }
  }
  final urls = <String>[];
  for (final n in surahs) {
    final s = await ref.read(quranSourceProvider).surah(n); // يحفظ النص أيضًا
    urls.addAll(s.recitation);
  }
  return ref.read(ayahAudioCacheProvider).prefetch(urls);
}

/// نص السور صغير (نحو 2 كيلوبايت للسورة على الشبكة)، فيُحفظ كله أول مرة: يفتح
/// الطفل أي فانوس بلا إنترنت، ويعرف الأهل ما حُفظت تلاوته.
Future<void> _keepHifzText(Ref ref) async {
  const key = 'hifz_text_saved';
  final settings = ref.read(settingsRepositoryProvider);
  if (await settings.read(key) == kQuranReciter) return;
  for (final n in (await ref.read(hifzRepositoryProvider).index()).order) {
    await ref.read(quranSourceProvider).surah(n);
  }
  await AppDatabase.quietly(() => settings.write(key, kQuranReciter));
}
