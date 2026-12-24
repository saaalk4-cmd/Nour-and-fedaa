import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/data/repositories/placement_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/level_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// درس بسؤالين في قسم ومستوى، إجابة كل منهما الخيار الأول.
Lesson _lesson(String section, int level) => Lesson.fromJsonString(jsonEncode({
      'id': '${section}_$level',
      'title': 'درس',
      'band': 'atfal',
      'section': section,
      'level': level,
      'source_type': 'educational',
      'steps': [
        for (var i = 0; i < 2; i++)
          {
            'type': 'choose',
            'question': 'سؤال $i',
            'options': ['صح', 'خطأ', 'خطأ أيضًا'],
            'answer': 0,
          },
        {'type': 'reward', 'stars': 1},
      ],
    }));

/// درس سورة واحدة.
Lesson _surah(int surah, int level) => Lesson.fromJsonString(jsonEncode({
      'id': 'q_$surah',
      'title': 'سورة $surah',
      'band': 'atfal',
      'section': 'quran',
      'level': level,
      'source_type': 'quran',
      'steps': [
        {'type': 'surah', 'surah': surah},
        {'type': 'reward', 'stars': 1},
      ],
    }));

const _right = 0, _wrong = 1;

LevelCheck _check() => LevelCheck(
      band: AgeBand.atfal,
      questions: [
        LevelQuestion(_lesson('arabic', 1), 0),
        LevelQuestion(_lesson('prayer', 1), 0),
        LevelQuestion(_lesson('arabic', 1), 1),
        LevelQuestion(_lesson('arabic', 2), 0),
      ],
      surahs: [_surah(1, 1), _surah(114, 1), _surah(110, 2), _surah(105, 3)],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a track stops at the first wrong or skipped answer, others go on', () {
    final c = _check();
    expect(c.next(const {}), 0);
    expect(c.next(const {0: _right}), 1);
    expect(c.next(const {0: _right, 1: _wrong}), 2);
    expect(c.next(const {0: _right, 1: _wrong, 2: _right}), 3);
    expect(c.next(const {0: _right, 1: _wrong, 2: _right, 3: _right}), isNull);
    // خطأ في أول سؤال عربي، أو «لا أعرف»: لا سؤال عربي أصعب بعده.
    for (final miss in [_wrong, null]) {
      expect(c.next({0: miss}), 1);
      expect(c.next({0: miss, 1: _right}), isNull);
    }
  });

  test('what is left never grows, so the bar only moves forward', () {
    final c = _check();
    expect(c.left(const {}), 4);
    expect(c.left(const {0: _right}), 3);
    expect(c.left(const {0: _wrong}), 1);
    expect(c.left(const {0: _wrong, 1: _right}), 0);
  });

  test('a level is passed only when all its questions are right', () {
    final c = _check();
    Map<String, int> levels(Map<int, int?> answers) =>
        c.placement(answers, const {}).levels;
    expect(levels(const {0: _right, 1: _right, 2: _right, 3: _right}),
        {'arabic': 3, 'salah': 2, 'quran': 1});
    expect(levels(const {0: _right, 1: _wrong, 2: _right, 3: _wrong}),
        {'arabic': 2, 'salah': 1, 'quran': 1});
    expect(levels(const {0: _right, 1: _right, 2: _wrong}),
        {'arabic': 1, 'salah': 2, 'quran': 1});
    expect(levels(const {0: null, 1: null}),
        {'arabic': 1, 'salah': 1, 'quran': 1});
  });

  test('the test never starts a child above level 3', () {
    final c = LevelCheck(
        band: AgeBand.nashia,
        questions: [LevelQuestion(_lesson('arabic', 3), 0)],
        surahs: const []);
    expect(c.placement(const {0: _right}, const {}).levels,
        {'arabic': kMaxStartLevel});
  });

  test('the Quran starts at the first surah the child does not know', () {
    final c = _check();
    int quran(Set<int> known) => c.placement(const {}, known).levels['quran']!;
    expect(quran(const {}), 1);
    expect(quran(const {114}), 1);
    expect(quran(const {1, 114}), 2);
    expect(quran(const {1, 114, 110}), 3);
    expect(quran(const {1, 114, 110, 105}), 3, reason: 'آخر مستوى');
    final p = c.placement(const {}, const {1, 114});
    expect(p.surahs, {1, 114});
    expect(p.band, AgeBand.atfal);
  });

  test('levels belong to the age they were tested at, surahs stay', () {
    const p =
        Placement(band: AgeBand.atfal, levels: {'arabic': 3}, surahs: {112});
    expect(p.start('arabic', AgeBand.atfal), 3);
    expect(p.start('salah', AgeBand.atfal), 1);
    expect(p.start('arabic', AgeBand.nashia), 1,
        reason: 'المستوى 3 عند الأطفال حروف وحركات، وعند الناشئة أزمنة الفعل');
    expect(p.start(null, AgeBand.atfal), 1);
    // نتيجة قديمة لا تعرف فئتها تبقى كما كانت.
    expect(
        const Placement(levels: {'arabic': 2}).start('arabic', AgeBand.nashia),
        2);
  });

  group('the bundled checks', () {
    final lessons = LessonRepository();
    final repo = PlacementRepository(lessons: lessons);
    const sections = {
      'arabic': 'arabic',
      'salah': 'prayer',
      'maa_la_yasa': 'aqeedah',
    };

    test('toddlers have none: they start from the beginning', () async {
      expect(await repo.checkFor(AgeBand.buraem), isNull);
    });

    for (final band in [AgeBand.atfal, AgeBand.nashia, AgeBand.murahiqun]) {
      test('${band.name}: approved lesson questions, with their voice',
          () async {
        final c = (await repo.checkFor(band))!;
        expect(c.band, band);
        expect(c.questions.length, lessThanOrEqualTo(8));
        for (final q in c.questions) {
          final at = '${q.lesson.id}[${q.index}]';
          expect(q.lesson.band, band, reason: at);
          expect(q.step.type, StepType.choose, reason: at);
          expect(q.step.audio, isNotNull, reason: '$at بلا صوت');
          expect(File(q.step.audio!).existsSync(), isTrue, reason: at);
          // سؤال على آية يحتاج الإنترنت، والاختبار أول ما يُفتح بعد التثبيت.
          expect(q.step.ayah, 0, reason: at);
          // كل سؤال ديني من درس روجع، والباقي لغة عربية لا محتوى ديني فيها.
          expect(
              q.lesson.contentVerified ||
                  (q.lesson.section == 'arabic' &&
                      q.lesson.sourceType == 'educational'),
              isTrue,
              reason: '$at لم يُراجع');
        }
        expect({for (final q in c.questions) (q.lesson.id, q.index)},
            hasLength(c.questions.length));
      });

      test('${band.name}: asks what changes the start, and nothing else',
          () async {
        final c = (await repo.checkFor(band))!;
        for (final e in sections.entries) {
          final all = await lessons.bySection(e.value, band);
          final top = all.map((l) => l.level).reduce((a, b) => a > b ? a : b);
          final asked = [
            for (final q in c.questions)
              if (q.track == e.key) q.level
          ];
          // المستوى الأخير لا يُسأل عنه: لا شيء بعده ينتقل إليه الطفل.
          final want = [for (var l = 1; l < top && l < kMaxStartLevel; l++) l];
          expect(asked.toSet(), want.toSet(), reason: '${band.name}/${e.key}');
          expect(asked, List.of(asked)..sort(), reason: 'من الأسهل إلى الأصعب');
          for (final l in want) {
            expect(asked.where((a) => a == l).length, greaterThanOrEqualTo(2),
                reason: 'إجابة واحدة قد تكون تخمينًا: ${band.name}/${e.key}');
          }
        }
        expect(c.questions.every((q) => sections.containsKey(q.track)), isTrue,
            reason: 'القرآن بالسور التي يحفظها، لا بأسئلة');
        final quran = await lessons.bySection('quran', band);
        expect([for (final l in c.surahs) l.id], [for (final l in quran) l.id]);
        expect(c.surahs.every((l) => l.surahs.length == 1), isTrue);
      });
    }
  });

  group('storage', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() async {
      await databaseFactory.setDatabasesPath(
          Directory.systemTemp.createTempSync('buraq_test').path);
      await AppDatabase.instance.close();
    });

    test('the result is kept, and a retake replaces all of it', () async {
      final repo = PlacementRepository();
      expect((await repo.of(1)).isEmpty, isTrue);
      await repo.save(
          1,
          const Placement(
              band: AgeBand.atfal,
              levels: {'arabic': 2, 'salah': 1},
              surahs: {1, 114}));
      var p = await repo.of(1);
      expect(p.band, AgeBand.atfal);
      expect(p.levels, {'arabic': 2, 'salah': 1});
      expect(p.surahs, {1, 114});

      await repo.save(
          1, const Placement(band: AgeBand.nashia, levels: {'arabic': 3}));
      p = await repo.of(1);
      expect(p.band, AgeBand.nashia);
      expect(p.levels, {'arabic': 3});
      expect(p.surahs, isEmpty);
      expect((await repo.of(2)).isEmpty, isTrue);
    });

    test('results saved by older versions still open', () async {
      final db = await AppDatabase.instance.database;
      for (final e in {'quran': 2, 'salah': 1}.entries) {
        await db.insert(
            'placement', {'child_id': 7, 'track': e.key, 'level': e.value});
      }
      final p = await PlacementRepository().of(7);
      expect(p.band, isNull);
      expect(p.levels, {'quran': 2, 'salah': 1});
      expect(p.surahs, isEmpty);
    });
  });
}
