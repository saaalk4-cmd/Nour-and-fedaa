import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/badge_repository.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/hifz_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/review_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/badges.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/hifz_sky.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/hifz/hifz_seals_screen.dart';
import 'package:buraq/features/hifz/hifz_sky_screen.dart';
import 'package:buraq/features/hifz/hifz_tile.dart';
import 'package:buraq/features/hifz/lantern.dart';
import 'package:buraq/features/hifz/surah_practice_screen.dart';
import 'package:buraq/features/hifz/surah_sheet.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/lesson/ayah_text.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:buraq/features/lesson/meanings_view.dart';
import 'package:buraq/features/parent/certificate.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:buraq/features/recite/recite_screen.dart';
import 'package:buraq/features/review/review_today_screen.dart';
import 'package:buraq/features/lesson/quran_hadith_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/app_font.dart';
import 'helpers/buttons_tappable.dart';

/// الفهرس من ملفه مباشرة (ذاكرة rootBundle لا تعبر من اختبار لآخر).
final _index = SurahIndex.fromJsonString(
    File('assets/content/surah_index.json').readAsStringSync());

const _kid = Child(
    id: 1, nickname: 'نجمة', avatar: 'star', birthYear: 2017, birthMonth: 1);

/// حفظ الطفل في الذاكرة بلا قاعدة بيانات.
class _MemHifz extends HifzRepository {
  _MemHifz({Map<int, int>? days, Map<int, DateTime>? sealed})
      : days = {...?days},
        sealed = {...?sealed};

  final Map<int, int> days;
  final Map<int, DateTime> sealed;
  final done = <int, Set<int>>{};
  final last = <int, int>{};

  /// ما سجّلته الشاشات من تدريب في هذا الاختبار.
  final practicedNow = <int>[];

  @override
  Future<HifzSky> sky(int childId,
          {List<String> due = const [], List<String> today = const []}) async =>
      HifzSky([
        for (final n in _index.order)
          SurahLight(
            surah: n,
            name: _index.names[n]!,
            ayahs: kKnownAyahCounts[n]!,
            days: days[n] ?? 0,
            done: {...?done[n]},
            lastPart: last[n],
            sealedOn: sealed[n],
            due: due.any((l) => _index.lessons[l]?.first == n),
          ),
      ], current: today.isEmpty ? null : _index.lessons[today.first]?.first);

  @override
  Future<void> practiced(int childId, List<int> surahs,
      {Iterable<int> parts = const [], DateTime? now}) async {
    practicedNow.addAll(surahs);
    for (final n in surahs) {
      days[n] = (days[n] ?? 0) + 1;
      (done[n] ??= {}).addAll(parts);
    }
  }

  @override
  Future<void> openPart(int childId, int surah, int part) async =>
      last[surah] = part;

  @override
  Future<void> seal(int childId, int surah, {DateTime? on}) async =>
      sealed[surah] = on ?? DateTime(2026, 12, 24);

  @override
  Future<void> unseal(int childId, int surah) async => sealed.remove(surah);
}

/// رمز ولي الأمر في الاختبار 1234.
class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';
  @override
  Future<Duration> pinWait() async => Duration.zero;
}

class _MemReview extends ReviewRepository {
  final recorded = <(Set<String>, bool)>[];
  @override
  Future<void> recordReview(int childId, String lessonId,
          {required bool remembered, DateTime? now}) async =>
      recorded.add(({lessonId}, remembered));
  @override
  Future<void> recordDue(int childId, Iterable<String> lessons,
          {required bool remembered, DateTime? now}) async =>
      recorded.add((lessons.toSet(), remembered));
}

/// قارئ وهمي: كل آية تنتظر أن ينهيها الاختبار، أو يتعذّر صوتها.
class _Reciter implements QuranPlayer {
  final started = <List<String>>[];
  final repeats = <int>[];
  bool offline = false;

  /// تلاوة تتأخر حتى يصل صوتها.
  Completer<void>? slow;
  int _run = 0;
  Completer<void>? _ayah;

  bool get playing => _ayah != null && !_ayah!.isCompleted;
  void finishAyah() => _ayah!.complete();

  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    final run = ++_run;
    started.add(urls);
    repeats.add(repeatEach);
    await slow?.future;
    for (var i = 0; i < urls.length; i++) {
      for (var r = 0; r < repeatEach; r++) {
        if (run != _run || offline) return;
        onAyah?.call(i);
        await (_ayah = Completer<void>()).future;
      }
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    if (playing) _ayah!.complete();
  }
}

/// الفاتحة والإخلاص من ملفات المصدر المحفوظة للاختبار (لا نص يُكتب يدويًا)،
/// وسورة طويلة بكلام عادي مكان نصها: الشاشة لا تتغير بالمحتوى.
Surah _surah(int n) {
  List<Map<String, dynamic>> file(int n) => ((jsonDecode(
              File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
          as Map<String, dynamic>)['data'] as List)
      .cast<Map<String, dynamic>>();
  if (n == 1 || n == 112) {
    return parseSurah(n, file(n), fatiha: n == 1 ? null : file(1));
  }
  return Surah(
      number: n,
      name: 'سورة ${_index.names[n]}',
      basmala: parseSurah(112, file(112), fatiha: file(1)).basmala,
      ayahs: [
        for (var i = 1; i <= kKnownAyahCounts[n]!; i++)
          Ayah(
              number: n * 1000 + i,
              numberInSurah: i,
              text: 'كلام تجريبي مكان الآية رقم $i بطولها المعتاد',
              audioUrl: 'https://a/$n/$i.mp3'),
      ]);
}

class _Recorder implements VoiceRecorder {
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<void> start(String path) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _Recordings extends RecitationStore {
  /// الآيات المسجّلة.
  final ayahs = <int>{};
  @override
  Future<String> pathFor(int childId, int surah, int ayah) async => 'x.m4a';
  @override
  Future<bool> has(int childId, int surah, int ayah) async =>
      ayahs.contains(ayah);
  @override
  Future<Map<int, Set<int>>> recorded(int childId) async => {
        for (final n in kKnownAyahCounts.keys) n: {...ayahs}
      };
  @override
  Future<Map<int, int>> stars(int childId, int surah) async => const {};
  @override
  Future<void> clearRating(int childId, int surah, int ayah) async =>
      ayahs.add(ayah);
}

class _NoProgress extends ProgressRepository {
  @override
  Future<int> complete(
          {required int childId,
          required String lessonId,
          required int stars,
          int? mistakes,
          DateTime? now}) async =>
      stars;
  @override
  Future<bool> isDone(int childId, String lessonId) async => false;
}

class _NoBadges extends BadgeRepository {
  @override
  Future<List<BadgeDef>> evaluate(int childId,
          {DateTime? now, List<CourseSession> course = const []}) async =>
      const [];
}

class _NoSessions extends SessionRepository {
  @override
  Future<List<CourseSession>> forChild(Child c, {DateTime? now}) async =>
      const [];
}

class _World {
  _World({Map<int, int>? days, Map<int, DateTime>? sealed})
      : hifz = _MemHifz(days: days, sealed: sealed);

  final _MemHifz hifz;
  final reciter = _Reciter();
  final review = _MemReview();
  final recordings = _Recordings();
  late GoRouter router;

  List<String> due = const [], today = const [];

  String get at =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;
}

/// التطبيق مصغّرًا: شاشات الحفظ كلها ومساراتها كما في التطبيق.
Future<void> _open(WidgetTester t, _World w, String location,
    {Size size = const Size(392, 850),
    double font = 1,
    Widget? home,
    List<Override> overrides = const []}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  w.router = GoRouter(initialLocation: location, routes: [
    GoRoute(path: '/', builder: (_, __) => home ?? const SizedBox()),
    GoRoute(path: '/hifz', builder: (_, __) => const HifzSkyScreen()),
    GoRoute(
        path: '/hifz/:surah',
        builder: (_, s) =>
            SurahPracticeScreen(surah: int.parse(s.pathParameters['surah']!))),
    GoRoute(
        path: '/recite/:surah',
        builder: (_, s) =>
            ReciteScreen(surah: int.parse(s.pathParameters['surah']!))),
    GoRoute(
        path: '/review/quiz/:surah',
        builder: (_, s) => NextAyahQuizScreen(
            surah: int.parse(s.pathParameters['surah']!),
            due: s.uri.queryParameters['due'] == '1')),
    GoRoute(
        path: '/parent/hifz/:id',
        builder: (_, s) =>
            HifzSealsScreen(childId: int.parse(s.pathParameters['id']!))),
  ]);
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      selectedChildProvider.overrideWith((_) async => _kid),
      selectedChildIdProvider.overrideWith((_) => _kid.id),
      childrenProvider.overrideWith((_) async => const [_kid]),
      settingsRepositoryProvider.overrideWithValue(_MemSettings()),
      hifzRepositoryProvider.overrideWithValue(w.hifz),
      hifzSkyProvider
          .overrideWith((_, id) => w.hifz.sky(id, due: w.due, today: w.today)),
      reviewRepositoryProvider.overrideWithValue(w.review),
      dueReviewProvider.overrideWith((_) async => const []),
      quranPlayerProvider.overrideWithValue(w.reciter),
      surahProvider.overrideWith((_, n) async => _surah(n)),
      meaningsProvider.overrideWith((_, __) async => null),
      voiceRecorderProvider.overrideWithValue(_Recorder()),
      recitationStoreProvider.overrideWithValue(w.recordings),
      ...overrides,
    ],
    child: MaterialApp.router(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      routerConfig: w.router,
      builder: (c, page) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(font)),
        child: Directionality(
            textDirection: TextDirection.rtl, child: PhoneWidth(child: page!)),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

Finder _k(String key) => find.byKey(Key(key));

String _text(WidgetTester t, String key) => t.widget<Text>(_k(key)).data!;

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_k(key));
  await t.pumpAndSettle();
  await t.tap(_k(key));
  await t.pumpAndSettle();
}

/// يعود إلى أول الصفحة ليقرأ ما فيه.
Future<String> _topText(WidgetTester t, String key) async {
  await t.scrollUntilVisible(_k(key), -200,
      scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
  return _text(t, key);
}

/// يمرّر سماء الحفظ حتى يظهر فانوس السورة، ثم يفتحها.
Future<void> _tapSurah(WidgetTester t, int n) async {
  await t.scrollUntilVisible(_k('hifz_$n'), 200,
      scrollable: find
          .descendant(of: _k('hifz_page'), matching: find.byType(Scrollable))
          .first);
  await _tap(t, 'hifz_$n');
}

Future<void> _pin(WidgetTester t, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(find.byKey(ValueKey('key_$d')));
    await t.pump();
  }
  await t.pumpAndSettle();
}

SurahLantern _lantern(WidgetTester t, int n) => t.widget(
    find.descendant(of: _k('hifz_$n'), matching: find.byType(SurahLantern)));

Future<void> _heardAyah(WidgetTester t, _World w) async {
  w.reciter.finishAyah();
  await t.pump();
  await t.pump();
}

/// نصوص الآيات المغطّاة على الشاشة (لونها شفاف ويقرؤها القارئ «آية مخفية»).
int _hidden(WidgetTester t, String key) {
  var n = 0;
  t.widget<Text>(_k(key)).textSpan!.visitChildren((s) {
    if (s is TextSpan && s.semanticsLabel == 'آية مخفية') n++;
    return true;
  });
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // هنا لا في مجموعة بعينها، فكل اختبار يعمل وحده أيضًا.
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_hifz').path);
    await loadAppFont();
  });

  group('the surah index', () {
    test('is the same as the lesson files', () {
      final lessons = <String, List<int>>{};
      for (final f in Directory('assets/content/lessons').listSync()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        final l = Lesson.fromJsonString(f.readAsStringSync());
        final surahs = {
          for (final s in l.steps)
            if (s.type == StepType.surah) s.surah
        }.toList();
        if (surahs.isEmpty) continue;
        lessons[l.id] = surahs;
        // السورة التي تُراجع مع الدرس هي أول سوره.
        expect(surahs.first, surahOf(l), reason: l.id);
      }
      expect(_index.lessons, lessons,
          reason: 'شغّل python3 -I tool/surah_index.py');
    });

    test('has the opening surah, then the short surahs upwards', () {
      expect(_index.order, [1, for (var n = 114; n >= 78; n--) n]);
      expect(_index.names[1], 'الفاتحة');
      expect(_index.names[78], 'النبأ');
      for (final n in _index.order) {
        expect(kKnownAyahCounts, contains(n));
        // كل سورة لها درس في المنهج.
        expect(_index.lessons.values.any((v) => v.contains(n)), isTrue,
            reason: '$n');
      }
    });
  });

  group('the practice log', () {
    test('keeps each day once, and the last sixty days', () {
      var log = const HifzLog();
      log = log.add(112, '2026-12-01').add(112, '2026-12-01');
      expect(log.days, {
        112: ['2026-12-01']
      });
      for (var i = 0; i < 70; i++) {
        log = log.add(1, 'day$i');
      }
      expect(log.days[1], hasLength(HifzLog.keep));
      expect(log.days[1]!.last, 'day69');
      expect(log.has(1, 'day9'), isFalse);
      expect(log.has(112, '2026-12-01'), isTrue);
      expect(HifzLog.decode(log.encode()).days, log.days);
    });

    test('remembers the finished parts of a long surah, and the last one open',
        () {
      const empty = HifzLog();
      final log = empty
          .addParts(78, [2])
          .addParts(78, [0, 2])
          .at(78, 2)
          .at(79, HifzLog.whole)
          .add(78, '2026-12-24');
      expect(log.parts, {
        78: {0, 2}
      });
      expect(log.last, {78: 2, 79: -1});
      // لا جديد: السجل نفسه، فلا يُكتب مرة أخرى.
      expect(identical(log.addParts(78, [0]), log), isTrue);
      expect(identical(log.at(78, 2), log), isTrue);
      expect(identical(log.add(78, '2026-12-24'), log), isTrue);
      final back = HifzLog.decode(log.encode());
      expect(back.days, log.days);
      expect(back.parts, log.parts);
      expect(back.last, log.last);
      // سجل من نسخة سابقة: أيام فقط.
      final old = HifzLog.decode('{"v":1,"days":{"78":["2026-12-20"]}}');
      expect(old.days[78], ['2026-12-20']);
      expect(old.parts, isEmpty);
      expect(old.last, isEmpty);
    });

    test('a damaged record starts again instead of failing', () {
      for (final raw in [
        null,
        '',
        'x',
        '[]',
        '{}',
        '{"days":{"a":["b"]}}',
        '{"days":{"1":["b"]},"parts":7}',
      ]) {
        expect(HifzLog.decode(raw).days, isEmpty, reason: '$raw');
      }
      // جزء غريب لا يضيّع ما معه.
      final odd = HifzLog.decode(
          '{"days":{"1":["2026-12-20",5]},"parts":{"78":[1,"x"]},"last":{"78":"x"}}');
      expect(odd.days[1], ['2026-12-20']);
      expect(odd.parts[78], {1});
      expect(odd.last, isEmpty);
    });
  });

  group('light', () {
    SurahLight light(int days, {DateTime? sealed}) => SurahLight(
        surah: 112, name: 'الإخلاص', ayahs: 4, days: days, sealedOn: sealed);

    test('grows with every day of practice until it is full', () {
      expect(light(0).glow, 0);
      expect(light(1).glow, closeTo(0.3, 0.001));
      for (var d = 1; d < SurahLight.fullAfter; d++) {
        expect(light(d + 1).glow, greaterThan(light(d).glow));
        expect(light(d).full, isFalse);
      }
      expect(light(7).glow, 1);
      expect(light(30).glow, 1);
      expect(light(7).sealed, isFalse, reason: 'لا يختم إلا ولي الأمر');
    });

    test('a long surah is not full until all its parts are done', () {
      SurahLight naba(int days, int parts, {DateTime? sealed}) => SurahLight(
          surah: 78,
          name: 'النبأ',
          ayahs: 40,
          days: days,
          done: {for (var i = 0; i < parts; i++) i},
          sealedOn: sealed);
      expect(naba(0, 0).parts, 8);
      // مقطع واحد أسبوعين: نوره ثابت ولا يكتمل.
      expect(naba(14, 1).full, isFalse);
      expect(naba(14, 1).glow, naba(7, 1).glow);
      expect(naba(14, 1).glow, lessThan(0.4));
      // كل مقطع جديد يزيده، وآخرها يكمله.
      for (var k = 1; k < 8; k++) {
        expect(naba(7, k + 1).glow, greaterThan(naba(7, k).glow));
        expect(naba(7, k).full, isFalse);
      }
      expect((naba(7, 8).full, naba(7, 8).glow), (true, 1));
      // المقاطع كلها في يوم واحد لا تكمله: التكرار على أيام هو ما يثبّت.
      expect(naba(1, 8).glow, closeTo(0.3, 0.001));
      expect(
          naba(3, 2).status, 'تدرّبت عليها 3 أيام، وأتممت مقطعين من 8 مقاطع');
      expect(naba(3, 5).status, 'تدرّبت عليها 3 أيام، وأتممت 5 من 8 مقاطع');
      expect(naba(3, 8).status, 'تدرّبت عليها 3 أيام');
      expect(naba(3, 0).status, 'تدرّبت عليها 3 أيام');
      expect(naba(1, 1, sealed: DateTime(2026, 12, 1)).glow, 1);
      expect([
        for (final n in [1, 2, 9]) partLeft(n)
      ], [
        'مقطع واحد',
        'مقطعان',
        '9 مقاطع'
      ]);
      // سورة من مقطعين.
      const duha =
          SurahLight(surah: 93, name: 'الضحى', ayahs: 11, days: 1, done: {0});
      expect(duha.status, 'تدرّبت عليها يومًا واحدًا، وأتممت مقطعًا من مقطعين');
      expect([partCount(2), partCount(8)], ['مقطعين', '8 مقاطع']);
      // لا سورة في القائمة تزيد مقاطعها على ما تكتبه الشاشات.
      for (final n in _index.order) {
        expect(surahParts(kKnownAyahCounts[n]!).length, lessThanOrEqualTo(9));
      }
    });

    test('a sealed surah shines whatever its days', () {
      final l = light(0, sealed: DateTime(2026, 12, 1));
      expect((l.glow, l.started, l.full), (1, true, true));
      expect(l.status, 'عليها ختم الحفظ');
    });

    test('Arabic counts', () {
      expect(light(0).status, 'لم تبدأ بعد');
      expect(light(1).status, 'تدرّبت عليها يومًا واحدًا');
      expect(light(2).status, 'تدرّبت عليها يومين');
      expect(light(3).status, 'تدرّبت عليها 3 أيام');
      expect(light(11).status, 'تدرّبت عليها 11 يومًا');
      expect([
        for (final n in [1, 2, 3, 6]) dayLeft(n)
      ], [
        'يوم واحد',
        'يومان',
        '3 أيام',
        '6 أيام'
      ]);
      expect([
        for (final n in [1, 2, 10, 38]) lanternCount(n)
      ], [
        'فانوسًا واحدًا',
        'فانوسين',
        '10 فوانيس',
        '38 فانوسًا'
      ]);
      expect([ayahCount(3), ayahCount(40)], ['3 آيات', '40 آية']);
      expect(shortDate(DateTime(2026, 12, 4)), '4/12/2026');
    });

    test('a long surah is cut into parts that cover it all', () {
      expect(surahParts(8), isEmpty);
      expect(surahParts(10), isEmpty);
      expect(surahParts(11), [(1, 5), (6, 11)]);
      expect(surahParts(22), [(1, 5), (6, 10), (11, 15), (16, 22)]);
      for (final n in _index.order) {
        final ayahs = kKnownAyahCounts[n]!;
        final parts = surahParts(ayahs);
        if (parts.isEmpty) {
          expect(ayahs, lessThanOrEqualTo(10));
          continue;
        }
        expect(parts.first.$1, 1);
        expect(parts.last.$2, ayahs);
        for (var i = 1; i < parts.length; i++) {
          expect(parts[i].$1, parts[i - 1].$2 + 1);
        }
        for (final (a, b) in parts) {
          expect(b - a + 1, inInclusiveRange(3, 7), reason: '$n');
        }
      }
    });
  });

  group('saved on the device', () {
    setUp(() async {
      await AppDatabase.instance.close();
      await databaseFactory.setDatabasesPath(
          Directory.systemTemp.createTempSync('buraq_hifz').path);
    });

    Future<int> child([String name = 'نجمة']) =>
        ChildRepository().add(ChildDraft(
            nickname: name, avatar: 'star', birthYear: 2017, birthMonth: 1));

    /// درس فيه هذه السورة وحدها.
    String lessonOf(int surah) => _index.lessons.entries
        .firstWhere((e) => e.value.length == 1 && e.value.single == surah)
        .key;

    test('days of lessons and of practice count once each', () async {
      final id = await child();
      final repo = HifzRepository();
      final p = ProgressRepository();
      final day = DateTime(2026, 12, 20, 17);
      expect((await repo.sky(id)).started, 0);

      await p.complete(
          childId: id, lessonId: lessonOf(112), stars: 3, now: day);
      expect((await repo.sky(id)).bySurah(112)!.days, 1);
      // تدريب في يوم الدرس نفسه لا يزيده، وفي يوم آخر يزيده.
      await repo.practiced(id, [112], now: day);
      expect((await repo.sky(id)).bySurah(112)!.days, 1);
      await repo.practiced(id, [112, 1], now: day.add(const Duration(days: 1)));
      await repo.practiced(id, [112],
          now: day.add(const Duration(days: 1, hours: 2)));
      final sky = await repo.sky(id);
      expect(sky.bySurah(112)!.days, 2);
      expect(sky.bySurah(1)!.days, 1);
      expect(sky.started, 2);
      expect(sky.lights.map((l) => l.surah), _index.order);

      // طفل آخر لا يرى شيئًا من ذلك.
      expect((await repo.sky(await child('قمر'))).started, 0);
    });

    test('parts of a long surah are kept, and a finished lesson is all of them',
        () async {
      final id = await child();
      final repo = HifzRepository();
      await repo.practiced(id, [78], parts: [1]);
      await repo.practiced(id, [78], parts: [3]); // اليوم نفسه
      await repo.openPart(id, 78, 3);
      await repo.practiced(id, [112]);
      var sky = await repo.sky(id);
      var naba = sky.bySurah(78)!;
      expect((naba.days, naba.lastPart), (1, 3));
      expect(naba.done, {1, 3});
      expect(sky.bySurah(112)!.done, isEmpty);
      expect(sky.bySurah(79)!.lastPart, isNull);

      // تعديلات في اللحظة نفسها لا يمحو أحدها الآخر.
      await Future.wait([
        repo.practiced(id, [78], parts: [4]),
        repo.openPart(id, 78, 5),
        repo.practiced(id, [79], parts: [0]),
      ]);
      sky = await repo.sky(id);
      naba = sky.bySurah(78)!;
      expect(naba.done, {1, 3, 4});
      expect(naba.lastPart, 5);
      expect(sky.bySurah(79)!.done, {0});

      await ProgressRepository()
          .complete(childId: id, lessonId: lessonOf(78), stars: 3);
      expect((await repo.sky(id)).bySurah(78)!.partsLeft, 0);
    });

    test('a seal keeps its first date, and can be taken off', () async {
      final id = await child();
      final repo = HifzRepository();
      await repo.seal(id, 112, on: DateTime(2026, 12, 1));
      await repo.seal(id, 112, on: DateTime(2026, 12, 9));
      await repo.seal(id, 1, on: DateTime(2026, 12, 5));
      final sky = await repo.sky(id);
      expect(sky.sealed, 2);
      expect(sky.complete, isFalse);
      expect(sky.lastSeal, DateTime(2026, 12, 5));
      expect(sky.bySurah(112)!.sealedOn, DateTime(2026, 12, 1));

      await repo.unseal(id, 112);
      expect((await repo.sky(id)).bySurah(112)!.sealed, isFalse);
      expect(await repo.seals(id), {1: DateTime(2026, 12, 5)});
    });

    test('seals are not lesson badges', () async {
      final id = await child();
      await HifzRepository().seal(id, 112);
      await ProgressRepository().complete(childId: id, lessonId: 'a', stars: 3);
      final badges = BadgeRepository();
      expect((await badges.evaluate(id)).map((b) => b.id), ['first_lesson']);
      expect(await badges.earned(id), ['first_lesson']);
      expect(badgeById('hifz_112'), isNull);
    });

    test('sealing all of them completes the sky', () async {
      final id = await child();
      final repo = HifzRepository();
      for (final n in _index.order) {
        expect((await repo.sky(id)).complete, isFalse);
        await repo.seal(id, n, on: DateTime(2027, 1, n % 28 + 1));
      }
      final sky = await repo.sky(id);
      expect(sky.complete, isTrue);
      expect(sky.lastSeal, DateTime(2027, 1, 28));
    });

    test('due reviews and the session of today are marked', () async {
      final id = await child();
      final due = lessonOf(113), today = lessonOf(108);
      final sky = await HifzRepository()
          .sky(id, due: ['no_surah', due], today: ['no_surah', today]);
      expect([
        for (final l in sky.lights)
          if (l.due) l.surah
      ], [
        113
      ]);
      expect(sky.current, 108);
      expect((await HifzRepository().sky(id)).current, isNull);
    });

    test('deleting the child deletes the log and the seals', () async {
      final a = await child(), b = await child('قمر');
      final repo = HifzRepository();
      for (final id in [a, b]) {
        await repo.practiced(id, [112]);
        await repo.seal(id, 1);
      }
      await ChildRepository().delete(a);
      expect((await repo.log(a)).days, isEmpty);
      expect(await repo.seals(a), isEmpty);
      expect((await repo.log(b)).days, isNotEmpty);
      expect((await repo.seals(b)).keys, [1]);
    });

    test('a paused lesson does not ask for a review here', () async {
      final id = await child();
      final p = ProgressRepository();
      final lesson = lessonOf(113);
      await p.complete(
          childId: id,
          lessonId: lesson,
          stars: 3,
          now: DateTime.now().subtract(const Duration(days: 9)));
      ProviderContainer box({Set<String> paused = const {}}) {
        final c = ProviderContainer(overrides: [
          pausedLessonsProvider.overrideWith((_) => paused),
        ]);
        addTearDown(c.dispose);
        return c;
      }

      final open = await box().read(hifzSkyProvider(id).future);
      expect(open.bySurah(113)!.due, isTrue);
      expect(open.bySurah(113)!.days, 1);
      final shut = await box(paused: {lesson}).read(hifzSkyProvider(id).future);
      expect(shut.bySurah(113)!.due, isFalse);
    });
  });

  group('the sky', () {
    testWidgets('a new child is told what the lanterns are', (t) async {
      final w = _World();
      await _open(t, w, '/hifz');
      expect(_text(t, 'hifz_words'), startsWith('كل سورة هنا فانوس'));
      expect(_text(t, 'hifz_sealed'), 'أختام الحفظ: 0 من 38');
      expect(_k('hifz_today'), findsNothing);
      expect(_lantern(t, 1).glow, 0);
      // كل السور هنا، والنبأ آخرها وحدها في صفها.
      await _tapSurah(t, 78);
      expect(_text(t, 'sheet_name'), 'سورة النبأ');
      expect(_text(t, 'sheet_status'), 'لم تبدأ بعد');
      expect(
          _text(t, 'sheet_days'), 'بقي 7 أيام و8 مقاطع حتى يكتمل نور الفانوس');
      expect(find.text('40 آية في 8 مقاطع'), findsOneWidget);
    });

    testWidgets('a long surah shows what is left of its parts', (t) async {
      final w = _World(days: {78: 9, 112: 2})..hifz.done[78] = {0, 1, 2, 3, 4};
      await _open(t, w, '/hifz');
      await _tapSurah(t, 78);
      expect(
          _text(t, 'sheet_status'), 'تدرّبت عليها 9 أيام، وأتممت 5 من 8 مقاطع');
      expect(_text(t, 'sheet_days'), 'بقي 3 مقاطع حتى يكتمل نور الفانوس');
      final bars = t
          .widgetList<Container>(find.descendant(
              of: _k('sheet_parts'), matching: find.byType(Container)))
          .map((c) => (c.decoration! as BoxDecoration).color);
      expect(bars.where((c) => c == hifzGreen), hasLength(5));
      expect(bars, hasLength(8));
      Navigator.pop(t.element(_k('sheet_name')));
      await t.pumpAndSettle();
      await _topText(t, 'hifz_words');
      await _tapSurah(t, 112);
      expect(_k('sheet_parts'), findsNothing);
      expect(_text(t, 'sheet_days'), 'بقي 5 أيام حتى يكتمل نور الفانوس');
    });

    testWidgets(
        'shows the light, the seals, the reviews and the surah of today',
        (t) async {
      final w = _World(
          days: {112: 1, 113: 5, 114: 9}, sealed: {1: DateTime(2026, 12, 20)});
      w.due = [
        _index.lessons.entries.firstWhere((e) => e.value.first == 113).key
      ];
      w.today = [
        _index.lessons.entries.firstWhere((e) => e.value.first == 111).key
      ];
      await _open(t, w, '/hifz');
      expect(_text(t, 'hifz_words'), 'فانوس سورة الفلق ينتظر مراجعتك اليوم.');
      expect(_text(t, 'hifz_sealed'), 'أختام الحفظ: 1 من 38');
      expect(_lantern(t, 1).sealed, isTrue);
      expect(_lantern(t, 114).glow, 1);
      expect(_lantern(t, 113).glow, greaterThan(_lantern(t, 112).glow));
      expect(_lantern(t, 113).due, isTrue);
      expect(_lantern(t, 111).glow, 0);
      // سورة اليوم بلمسة واحدة من أعلى الصفحة.
      await _tap(t, 'hifz_today');
      expect(_text(t, 'sheet_name'), 'سورة المسد');
    });

    testWidgets('a sealed surah is reviewed, not sealed again', (t) async {
      final w = _World(sealed: {1: DateTime(2026, 12, 20)});
      await _open(t, w, '/hifz');
      await _tap(t, 'hifz_1');
      expect(_text(t, 'sheet_status'), 'عليها ختم الحفظ منذ 20/12/2026');
      expect(_k('sheet_seal'), findsNothing);
      expect(_k('sheet_days'), findsNothing);
      expect(_k('sheet_listen'), findsOneWidget);
      expect(_k('sheet_quiz'), findsOneWidget);
    });

    testWidgets('only the parent PIN puts the seal on', (t) async {
      final w = _World(days: {112: 7});
      await _open(t, w, '/hifz');
      await _tap(t, 'hifz_112');
      expect(_text(t, 'sheet_days'), startsWith('اكتمل نور الفانوس'));
      await _tap(t, 'sheet_seal');
      expect(find.textContaining('هل سمعت سورة الإخلاص من طفلك غيبًا؟'),
          findsOneWidget);
      await _pin(t, '1111');
      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      expect(w.hifz.sealed, isEmpty);
      await _pin(t, '1234');
      expect(w.hifz.sealed.keys, [112]);
      expect(_text(t, 'hifz_party'), 'حفظت سورة الإخلاص');
      await _tap(t, 'hifz_party_done');
      expect(_k('hifz_party'), findsNothing);
      expect(_lantern(t, 112).sealed, isTrue);
      expect(await _topText(t, 'hifz_sealed'), 'أختام الحفظ: 1 من 38');
    });

    testWidgets('closing the PIN leaves the surah as it was', (t) async {
      final w = _World(days: {112: 7});
      await _open(t, w, '/hifz');
      await _tap(t, 'hifz_112');
      await _tap(t, 'sheet_seal');
      await t.tap(find.text('إلغاء'));
      await t.pumpAndSettle();
      expect(w.hifz.sealed, isEmpty);
      expect(_k('hifz_party'), findsNothing);
      expect(_lantern(t, 112).sealed, isFalse);
    });

    testWidgets('the light has grown when the child comes back from practice',
        (t) async {
      final w = _World();
      await _open(t, w, '/hifz');
      expect(_lantern(t, 112).glow, 0);
      await _tap(t, 'hifz_112');
      await _tap(t, 'sheet_listen');
      expect(w.at, '/hifz/112');
      await _tap(t, 'practice_times_1');
      await t.tap(_k('surah_play'));
      await t.pump();
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      await _tap(t, 'practice_done');
      expect(w.at, '/hifz');
      expect(_lantern(t, 112).glow, closeTo(0.3, 0.001));
      expect(
          await _topText(t, 'hifz_words'), startsWith('نوّرت فانوسًا واحدًا!'));
    });

    testWidgets('each choice opens its screen, a due surah as a review',
        (t) async {
      final lesson =
          _index.lessons.entries.firstWhere((e) => e.value.first == 112).key;
      final w = _World(days: {112: 2})..due = [lesson];
      await _open(t, w, '/hifz');
      await _tap(t, 'hifz_112');
      await _tap(t, 'sheet_recite');
      expect(w.at, '/recite/112');
      w.router.pop();
      await t.pumpAndSettle();

      await _tap(t, 'hifz_112');
      expect(
          find.descendant(
              of: _k('sheet_quiz'), matching: find.text('راجعها اليوم')),
          findsOneWidget);
      await _tap(t, 'sheet_quiz');
      expect(w.at, '/review/quiz/112');
      expect(t.widget<NextAyahQuizScreen>(find.byType(NextAyahQuizScreen)).due,
          isTrue);
    });

    testWidgets('a full sky congratulates', (t) async {
      final w = _World(
          sealed: {for (final n in _index.order) n: DateTime(2026, 12, 20)});
      await _open(t, w, '/hifz');
      expect(_text(t, 'hifz_words'), startsWith('ما شاء الله!'));
      expect(_text(t, 'hifz_sealed'), 'أختام الحفظ: 38 من 38');
    });

    testWidgets('the screen reader hears each surah in one sentence',
        (t) async {
      final sem = t.ensureSemantics();
      final w = _World(days: {113: 2}, sealed: {1: DateTime(2026, 12, 20)});
      w.due = [
        _index.lessons.entries.firstWhere((e) => e.value.first == 113).key
      ];
      await _open(t, w, '/hifz');
      expect(find.bySemanticsLabel('سورة الفاتحة، 7 آيات، عليها ختم الحفظ'),
          findsOneWidget);
      expect(
          find.bySemanticsLabel('سورة الفلق، 5 آيات، تدرّبت عليها يومين، '
              'حان وقت مراجعتها'),
          findsOneWidget);
      sem.dispose();
    });
  });

  group('listen and repeat', () {
    testWidgets('a short surah is whole, each ayah three times', (t) async {
      final w = _World();
      await _open(t, w, '/hifz/112');
      expect(_k('practice_part_0'), findsNothing);
      await t.tap(_k('surah_play'));
      await t.pump();
      // البسملة وأربع آيات.
      expect(w.reciter.started.single, hasLength(5));
      expect(w.reciter.repeats, [3]);
      // يغيّر العدد أثناء التلاوة: يكمل القارئ من آيته بالعدد الجديد.
      for (var i = 0; i < 4; i++) {
        await _heardAyah(t, w);
      }
      await t.tap(_k('practice_times_1'));
      await t.pump();
      await t.pump();
      expect(w.reciter.repeats, [3, 1]);
      expect(w.reciter.started.last, hasLength(4));
      expect(w.hifz.practicedNow, isEmpty);
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      expect(w.hifz.practicedNow, [112]);
      expect(_k('practice_done'), findsOneWidget);
    });

    testWidgets('a long surah is practised part by part', (t) async {
      final w = _World();
      await _open(t, w, '/hifz/78');
      String shown() => t.widget<Text>(_k('ayahs')).textSpan!.toPlainText();
      expect(shown(), contains('﴿5﴾'));
      expect(shown(), isNot(contains('﴿6﴾')));
      expect(_k('basmala'), findsOneWidget);
      await t.tap(_k('practice_times_1'));
      await t.pump();
      await t.tap(_k('surah_play'));
      await t.pump();
      expect(w.reciter.started.single, hasLength(6));

      // مقطع آخر أثناء التلاوة: تتوقف، والمقطع الجديد بلا بسملة.
      await _tap(t, 'practice_part_1');
      expect(w.reciter.playing, isFalse);
      expect(shown(), contains('﴿6﴾'));
      expect(shown(), isNot(contains('﴿5﴾')));
      expect(_k('basmala'), findsNothing);
      await t.tap(_k('surah_play'));
      await t.pump();
      expect(w.reciter.started.last, [
        for (var i = 6; i <= 10; i++) 'https://a/78/$i.mp3',
      ]);
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      expect(w.hifz.practicedNow, [78]);
      expect(w.hifz.done[78], {1});

      await _tap(t, 'practice_part_-1');
      expect(shown(), contains('﴿40﴾'));
      expect(shown(), contains('﴿1﴾'));
    });

    testWidgets('a long surah opens where the child stopped, and goes on',
        (t) async {
      final w = _World(days: {78: 2})
        ..hifz.done[78] = {0, 1, 3}
        ..hifz.last[78] = 2;
      await _open(t, w, '/hifz/78');
      String shown() => t.widget<Text>(_k('ayahs')).textSpan!.toPlainText();
      Future<void> hearIt() async {
        await _tap(t, 'practice_times_1');
        await t.tap(_k('surah_play'));
        await t.pump();
        while (w.reciter.playing) {
          await _heardAyah(t, w);
        }
        await t.pumpAndSettle();
      }

      expect(shown(), contains('﴿11﴾'));
      expect(shown(), isNot(contains('﴿10﴾')));
      for (final i in [0, 1, 3]) {
        expect(_k('practice_part_done_$i'), findsOneWidget);
      }
      expect(_k('practice_part_done_2'), findsNothing);
      // زر المقطع المفتوح ظاهر على الشاشة وإن كان بعيدًا في الصف.
      final chip = t.getRect(_k('practice_part_2'));
      expect((chip.left >= 0, chip.right <= 392), (true, true));

      await hearIt();
      expect(w.hifz.done[78], {0, 1, 2, 3});
      expect(_k('practice_part_done_2'), findsOneWidget);
      expect(_k('practice_done'), findsNothing);
      // الثالث (4) أُتمّ من قبل، فالتالي هو الخامس.
      await _tap(t, 'practice_next');
      expect(shown(), contains('﴿21﴾'));
      expect(_k('practice_next'), findsNothing);
      expect(w.hifz.last[78], 4);

      // من قفز إلى آخر مقطع يعود إلى ما فاته قبله.
      await _tap(t, 'practice_part_7');
      await hearIt();
      await _tap(t, 'practice_next');
      expect(shown(), contains('﴿21﴾'));
    });

    testWidgets('hearing all of a long surah finishes all its parts',
        (t) async {
      final w = _World();
      await _open(t, w, '/hifz/86');
      await _tap(t, 'practice_part_-1');
      await _tap(t, 'practice_times_1');
      await t.tap(_k('surah_play'));
      await t.pump();
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      expect(w.hifz.done[86], {0, 1, 2});
      expect(w.hifz.last[86], HifzLog.whole);
      expect(_k('practice_done'), findsOneWidget);
      expect(_k('practice_next'), findsNothing);
      // ومن أتمّها كلها يراجعها مقطعًا بعد مقطع، حتى آخرها.
      await _tap(t, 'practice_part_1');
      await t.tap(_k('surah_play'));
      await t.pump();
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      await _tap(t, 'practice_next');
      await t.tap(_k('surah_play'));
      await t.pump();
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      expect(_k('practice_done'), findsOneWidget);
    });

    testWidgets('finishing the last missing part is the end, wherever it is',
        (t) async {
      final w = _World(days: {86: 1})
        ..hifz.done[86] = {0, 2}
        ..hifz.last[86] = 1;
      await _open(t, w, '/hifz/86');
      await _tap(t, 'practice_times_1');
      await t.tap(_k('surah_play'));
      await t.pump();
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      expect(w.hifz.done[86], {0, 1, 2});
      expect(_k('practice_done'), findsOneWidget);
      expect(_k('practice_next'), findsNothing);
    });

    testWidgets('a new part is read from its first ayah', (t) async {
      final w = _World();
      await _open(t, w, '/hifz/78', size: const Size(360, 592));
      double offset() => t
          .state<ScrollableState>(find
              .descendant(
                  of: find.byType(SurahStepView),
                  matching: find.byType(Scrollable))
              .first)
          .position
          .pixels;
      await t.dragFrom(t.getTopLeft(_k('ayahs')) + const Offset(60, 60),
          const Offset(0, -120));
      await t.pumpAndSettle();
      expect(offset(), greaterThan(0));
      await _tap(t, 'practice_part_1');
      expect(offset(), 0);
    });

    testWidgets('a slow recitation shows that it is on its way', (t) async {
      final w = _World()..reciter.slow = Completer<void>();
      await _open(t, w, '/hifz/112');
      await t.tap(_k('surah_play'));
      await t.pump(const Duration(milliseconds: 100));
      expect(_k('sound_ring'), findsNothing, reason: 'لا تومض مع كل تشغيل');
      await t.pump(const Duration(milliseconds: 600));
      expect(_k('sound_ring'), findsOneWidget);
      w.reciter.slow!.complete();
      await t.pump();
      await t.pump();
      expect(_k('sound_ring'), findsNothing);
      expect(w.reciter.playing, isTrue);
      // ومن أوقفها وهي في الطريق لا يبقى عنده شيء يدور.
      await t.tap(_k('surah_play'));
      await t.pump();
      w.reciter.slow = Completer<void>();
      await t.tap(_k('surah_play'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(_k('sound_ring'), findsOneWidget);
      await t.tap(_k('surah_play'));
      await t.pump();
      expect(_k('sound_ring'), findsNothing);
      w.reciter.slow!.complete();
      await t.pumpAndSettle();
    });

    testWidgets('starting from the last ayah is not a day of practice',
        (t) async {
      final w = _World();
      await _open(t, w, '/hifz/112');
      await _tap(t, 'practice_times_1');
      final surah = _surah(112);
      Future<void> tapAyah(int i) async {
        final box = AyahText.lineRects(_paragraph(t), surah.ayahs, i).first;
        final text = _paragraph(t).currentContext!.findRenderObject()!
            as RenderParagraph;
        await t.tapAt(text.localToGlobal(box.center));
        await t.pump();
        await t.pump();
      }

      await tapAyah(3);
      expect(w.reciter.started.single, [surah.ayahs.last.audioUrl]);
      await _heardAyah(t, w);
      await t.pumpAndSettle();
      expect(w.reciter.playing, isFalse);
      expect(w.hifz.practicedNow, isEmpty);
      expect(_k('practice_done'), findsNothing);

      // ثم من أولها حتى الثالثة: سمعها كلها على مرتين.
      await tapAyah(0);
      expect(w.reciter.started.last, hasLength(4));
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pumpAndSettle();
      expect(w.hifz.practicedNow, [112]);
    });

    testWidgets('without internet it counts nothing', (t) async {
      final w = _World()..reciter.offline = true;
      await _open(t, w, '/hifz/112');
      await t.tap(_k('surah_play'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(w.hifz.practicedNow, isEmpty);
      expect(_k('practice_done'), findsNothing);
    });

    testWidgets('hidden ayahs open little by little without moving a word',
        (t) async {
      final w = _World();
      await _open(t, w, '/hifz/112');
      final surah = _surah(112);
      List<List<Rect>> places() => [
            for (var i = 0; i < 4; i++)
              AyahText.lineRects(_paragraph(t), surah.ayahs, i)
          ];
      expect(_hidden(t, 'ayahs'), 0);
      expect(_k('practice_hint'), findsNothing);

      await _tap(t, 'practice_cover');
      final before = places();
      expect(_hidden(t, 'ayahs'), 4);
      expect(_k('practice_hint'), findsOneWidget);

      Future<void> tapFirst() async {
        final text = _paragraph(t).currentContext!.findRenderObject()!
            as RenderParagraph;
        await t.tapAt(text.localToGlobal(places()[0].first.center));
        await t.pumpAndSettle();
      }

      final first = surah.ayahs.first.text;
      await tapFirst();
      // أول كلمة ظاهرة والباقي مغطّى.
      expect(_hidden(t, 'ayahs'), 4);
      expect(_spans(t).any((s) => s == first.substring(0, first.indexOf(' '))),
          isTrue);
      expect(places(), before);
      await tapFirst();
      expect(_hidden(t, 'ayahs'), 3);
      expect(places(), before);
      await tapFirst();
      expect(_hidden(t, 'ayahs'), 4);
      expect(w.reciter.started, isEmpty, reason: 'اللمس يكشف ولا يشغّل');

      await _tap(t, 'practice_cover');
      expect(_hidden(t, 'ayahs'), 0);
    });
  });

  group('the other ways to practise', () {
    testWidgets('reciting from memory: covered, then shown after recording',
        (t) async {
      final w = _World();
      await _open(t, w, '/recite/112');
      expect(_hidden(t, 'recite_ayah'), 0);
      await _tap(t, 'recite_cover');
      expect(_hidden(t, 'recite_ayah'), 1);
      await _tap(t, 'recite_record');
      expect(_hidden(t, 'recite_ayah'), 1);
      expect(w.hifz.practicedNow, isEmpty);
      await _tap(t, 'recite_record');
      expect(_hidden(t, 'recite_ayah'), 0, reason: 'سجّلها: تظهر ليقارن');
      expect(w.hifz.practicedNow, [112]);
    });

    testWidgets('a part is finished when all its ayahs are recorded',
        (t) async {
      final w = _World()..recordings.ayahs.addAll([2, 3, 4]);
      await _open(t, w, '/recite/78');
      Future<void> record() async {
        await _tap(t, 'recite_record');
        await _tap(t, 'recite_record');
      }

      await record(); // الأولى: بقيت الخامسة
      expect(w.hifz.practicedNow, [78]);
      expect(w.hifz.done[78], isEmpty);
      for (var i = 0; i < 4; i++) {
        await _tap(t, 'recite_next');
      }
      await record();
      expect(w.hifz.done[78], {0});
      // سورة قصيرة لا مقاطع لها.
      await _open(t, w, '/recite/112');
      await record();
      expect(w.hifz.practicedNow.last, 112);
      expect(w.hifz.done[112], isEmpty);
    });

    Future<void> play(WidgetTester t, {required bool right}) async {
      final ayahs = [for (final a in _surah(112).ayahs) a.text];
      while (_k('quiz_counter').evaluate().isNotEmpty) {
        final prompt = _text(t, 'quiz_prompt');
        final next =
            ayahs[ayahs.indexWhere((a) => prompt.startsWith('$a ﴿')) + 1];
        for (var j = 0; j < 3; j++) {
          final text = t.widget<Text>(find
              .descendant(of: _k('quiz_option_$j'), matching: find.byType(Text))
              .first);
          if ((text.data == next) != right) continue;
          await _tap(t, 'quiz_option_$j');
          break;
        }
        await _tap(t, 'quiz_next');
      }
    }

    testWidgets('the game counts as practice, and as a review if one is due',
        (t) async {
      final w = _World();
      await _open(t, w, '/review/quiz/112');
      await play(t, right: true);
      expect(_text(t, 'quiz_verdict'), contains('كل تدريب يثبّت السورة'));
      expect(w.hifz.practicedNow, [112]);
      // لو كانت مستحقة ولم تتسع لها قائمة اليوم فقد راجعها الآن.
      expect(w.review.recorded.single.$2, isTrue);
    });

    testWidgets('a weak game asks to listen again and counts nothing',
        (t) async {
      final w = _World();
      await _open(t, w, '/review/quiz/112');
      await play(t, right: false);
      expect(_text(t, 'quiz_verdict'), contains('ثم أعد اللعبة'));
      expect(w.hifz.practicedNow, isEmpty);
      expect(w.review.recorded.single.$2, isFalse);
    });

    testWidgets('a due surah says when it comes back', (t) async {
      final w = _World();
      await _open(t, w, '/review/quiz/112?due=1');
      await play(t, right: true);
      expect(_text(t, 'quiz_verdict'), contains('نراجعها بعد مدة أطول'));
      expect(w.review.recorded.single.$1, contains('bs_s001_q'));
      expect(w.hifz.practicedNow, [112]);
    });
  });

  group('the parent', () {
    testWidgets('seals what the child knew before, and takes a mistake back',
        (t) async {
      final w = _World(days: {112: 3});
      await _open(t, w, '/parent/hifz/1');
      expect(_text(t, 'seals_count'), 'ختمت 0 من 38 سورة');
      expect(find.text('أيام التدريب: 3'), findsOneWidget);
      await _tap(t, 'seal_1');
      await _tap(t, 'seal_114');
      expect(w.hifz.sealed.keys, [1, 114]);
      expect(await _topText(t, 'seals_count'), 'ختمت 2 من 38 سورة');
      expect(find.text('خُتمت في 24/12/2026'), findsNWidgets(2));

      await _tap(t, 'unseal_114');
      await t.tap(find.text('إلغاء'));
      await t.pumpAndSettle();
      expect(w.hifz.sealed.keys, [1, 114]);
      await _tap(t, 'unseal_114');
      await _tap(t, 'unseal_confirm');
      expect(w.hifz.sealed.keys, [1]);
      expect(_k('seal_114'), findsOneWidget);
    });

    testWidgets('has a certificate for each surah, with the day of its seal',
        (t) async {
      final w = _World(sealed: {1: DateTime(2026, 12, 20)});
      await _open(t, w, '/parent/hifz/1');
      expect(_k('juz_certificate'), findsNothing);
      await _tap(t, 'surah_certificate_1');
      expect(_text(t, 'certificate_name'), 'نجمة');
      expect(_text(t, 'certificate_kind'), 'بحفظ سورة');
      final card = find.byType(CertificateCard);
      expect(find.descendant(of: card, matching: find.text('الفاتحة')),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('20/12/2026')),
          findsOneWidget);
    });

    testWidgets('has one certificate for the whole juz', (t) async {
      final w = _World(sealed: {
        for (final n in _index.order) n: DateTime(2026, 12, n == 78 ? 21 : 20)
      });
      await _open(t, w, '/parent/hifz/1');
      await _tap(t, 'juz_certificate');
      final card = find.byType(CertificateCard);
      expect(find.descendant(of: card, matching: find.text('الفاتحة وجزء عمّ')),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('21/12/2026')),
          findsOneWidget);
    });

    test('the shared message names the surah', () {
      expect(CertificateKind.surah.message('نجمة', 'الملك'),
          'مبارك لـنجمة حفظ سورة الملك! شهادة من براق 🏮');
      expect(CertificateKind.unit.message('نجمة', 'أنا مسلم'),
          'مبارك لـنجمة إتمام وحدة «أنا مسلم»! شهادة من براق 🏅');
      expect(CertificateKind.level.message('نجمة', 'أطفال 1'),
          'مبارك لـنجمة إتمام مستوى «أطفال 1»! شهادة من براق 🎓');
    });

    testWidgets('sees it in the report', (t) async {
      final w = _World(
          days: {112: 1, 113: 6, 111: 3}, sealed: {1: DateTime(2026, 12, 20)});
      final today = DateTime(2026, 12, 24);
      final sky = await w.hifz.sky(1);
      await _open(t, w, '/',
          home: const ChildReportScreen(childId: 1),
          overrides: [
            childReportProvider(1).overrideWith((_) async => ChildReport(
                  child: _kid,
                  days: [
                    for (var i = 6; i >= 0; i--)
                      (today.subtract(Duration(days: i)), 0)
                  ],
                  bySection: const {},
                  recent: const [],
                  badges: const [],
                  hifz: sky,
                )),
          ]);
      await t.scrollUntilVisible(_k('open_seals'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('الفاتحة وجزء عمّ: خُتمت 1 من 38 سورة'), findsOneWidget);
      // الأقرب إلى الختم أولًا.
      expect(_text(t, 'report_hifz_now'),
          'التدريب الآن على: الفلق، المسد، الإخلاص');
      await _tap(t, 'open_seals');
      expect(w.at, '/parent/hifz/1');
    });
  });

  group('lessons', () {
    /// درس سورته الإخلاص، وليس فيه إلا الاستماع ثم المكافأة.
    Future<void> finish(WidgetTester t, _World w, {bool review = false}) async {
      final lesson = Lesson.fromJson({
        'id': 'q_x',
        'title': 'درس',
        'band': 'nashia',
        'source_type': 'quran',
        'steps': [
          {'type': 'surah', 'surah': 112},
          {'type': 'reward', 'stars': 3},
        ],
      });
      await _open(t, w, '/',
          home: LessonScreen(lessonId: 'q_x', review: review),
          overrides: [
            lessonProvider('q_x').overrideWith((_) async => lesson),
            progressRepositoryProvider.overrideWithValue(_NoProgress()),
            badgeRepositoryProvider.overrideWithValue(_NoBadges()),
            sessionRepositoryProvider.overrideWithValue(_NoSessions()),
          ]);
      await t.tap(_k('surah_play'));
      await t.pump();
      expect(w.hifz.practicedNow, isEmpty);
      while (w.reciter.playing) {
        await _heardAyah(t, w);
      }
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(_k('next_button'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('a finished lesson is a day of practice for its surah',
        (t) async {
      final w = _World();
      await finish(t, w);
      expect(w.hifz.practicedNow, [112]);
    });

    testWidgets('and so is its review', (t) async {
      final w = _World();
      await finish(t, w, review: true);
      expect(w.hifz.practicedNow, [112]);
      // مراجعة الدرس نفسه للدرس وحده.
      expect(w.review.recorded.single.$1, {'q_x'});
      expect(w.review.recorded.single.$2, isTrue);
    });
  });

  testWidgets('the Quran section opens the sky for readers, not for toddlers',
      (t) async {
    for (final (age, open) in [(3, false), (6, true), (13, true)]) {
      final kid = Child(
          id: 1,
          nickname: 'نجمة',
          avatar: 'star',
          birthYear: DateTime.now().year - age,
          birthMonth: 1);
      const lesson = Lesson(
          id: 'q_x',
          title: 'سورة الإخلاص',
          band: AgeBand.atfal,
          sourceType: 'quran',
          steps: [LessonStep(StepType.surah, surah: 112)]);
      await _open(t, _World(days: {112: 2, 1: 1}), '/',
          home: const SectionScreen(sectionId: SectionIds.quran),
          overrides: [
            selectedChildProvider.overrideWith((_) async => kid),
            sectionLessonsProvider
                .overrideWith((_, __) async => const [lesson]),
            progressRepositoryProvider.overrideWithValue(_NoProgress()),
          ]);
      expect(_k('open_hifz'), open ? findsOneWidget : findsNothing,
          reason: '$age');
      if (open) expect(_text(t, 'hifz_tile_count'), 'نوّرت 2 من 38');
    }
  });

  testWidgets('the entry tile counts the lit lanterns, also after coming back',
      (t) async {
    final w = _World();
    await _open(t, w, '/',
        home: const Scaffold(body: Center(child: HifzSkyTile(childId: 1))));
    expect(_text(t, 'hifz_tile_count'), 'لكل سورة فانوس. نوّره!');
    await _tap(t, 'open_hifz');
    expect(w.at, '/hifz');
    w.hifz.days[112] = 1;
    w.router.pop();
    await t.pumpAndSettle();
    expect(_text(t, 'hifz_tile_count'), 'نوّرت 1 من 38');
  });

  group('fits every screen', () {
    final pages = <String, (String, Future<void> Function(WidgetTester))>{
      'sky': ('/hifz', (_) async {}),
      'end of the sky': (
        '/hifz',
        (t) => t.scrollUntilVisible(_k('hifz_78'), 300,
            scrollable: find.byType(Scrollable).first)
      ),
      'sheet': ('/hifz', (t) => _tapSurah(t, 1)),
      'due sheet': ('/hifz', (t) => _tapSurah(t, 113)),
      'practice': ('/hifz/112', (_) async {}),
      'long practice': ('/hifz/78', (t) => _tap(t, 'practice_cover')),
      'recite': ('/recite/112', (t) => _tap(t, 'recite_cover')),
      'seals': ('/parent/hifz/1', (_) async {}),
    };
    for (final (label, w, h, font) in [
      ('small phone', 360.0, 592.0, 1.0),
      ('small phone, large text', 360.0, 592.0, 1.5),
      ('phone, largest text', 392.0, 850.0, 2.0),
      ('tablet', 800.0, 1280.0, 1.0),
      ('tablet sideways', 1024.0, 552.0, 1.0),
    ]) {
      for (final MapEntry(key: name, value: (path, act)) in pages.entries) {
        testWidgets('$label: $name', (t) async {
          final sem = t.ensureSemantics();
          final world = _World(
              days: {112: 1, 113: 5, 114: 9},
              sealed: {1: DateTime(2026, 12, 20), 110: DateTime(2026, 12, 2)});
          world.due = [
            _index.lessons.entries.firstWhere((e) => e.value.first == 113).key
          ];
          world.today = [
            _index.lessons.entries.firstWhere((e) => e.value.first == 109).key
          ];
          await _open(t, world, path, size: Size(w, h), font: font);
          await act(t);
          expect(t.takeException(), isNull);
          await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(t, meetsGuideline(buttonsTappableGuideline));
          if (label != 'tablet sideways') {
            await expectLater(t, meetsGuideline(androidTapTargetGuideline));
          }
          sem.dispose();
        });
      }
    }
  });
}

GlobalKey _paragraph(WidgetTester t) =>
    t.widget<AyahText>(find.byType(AyahText)).paragraph;

/// نصوص الأجزاء الظاهرة من الآيات.
List<String> _spans(WidgetTester t) {
  final out = <String>[];
  t.widget<Text>(_k('ayahs')).textSpan!.visitChildren((s) {
    if (s is TextSpan &&
        s.text != null &&
        s.style?.color != Colors.transparent) {
      out.add(s.text!);
    }
    return true;
  });
  return out;
}
