import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/review_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/next_ayah_quiz.dart';
import 'package:buraq/features/review/review_today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/ink.dart';

/// مستودع مراجعة في الذاكرة: يسجّل النتائج بلا قاعدة بيانات.
class _MemReview extends ReviewRepository {
  final recorded = <(Set<String>, bool)>[];
  @override
  Future<void> recordDue(int childId, Iterable<String> lessons,
          {required bool remembered, DateTime? now}) async =>
      recorded.add((lessons.toSet(), remembered));
}

const _kid = Child(
    id: 3, nickname: 'قمر', avatar: 'moon', birthYear: 2016, birthMonth: 1);

final _ayahs = [for (var i = 1; i <= 6; i++) 'نص الآية رقم $i'];

final _surah = Surah(number: 112, name: 'سورة الإخلاص', ayahs: [
  for (var i = 0; i < _ayahs.length; i++)
    Ayah(number: i + 1, numberInSurah: i + 1, text: _ayahs[i], audioUrl: ''),
]);

const _hifz = Lesson(
  id: 'q_ikhlas',
  title: 'سورة الإخلاص',
  band: AgeBand.nashia,
  sourceType: 'quran',
  steps: [LessonStep(StepType.surah, surah: 112)],
);
const _adab = Lesson(
  id: 'adab_1',
  title: 'آداب الطعام',
  band: AgeBand.nashia,
  sourceType: 'hadith',
  steps: [LessonStep(StepType.listen)],
);

void main() {
  group('buildNextAyahQuiz', () {
    test('the right answer is always the next ayah, among distinct options',
        () {
      for (var seed = 0; seed < 20; seed++) {
        final qs = buildNextAyahQuiz(_ayahs, seed: seed);
        expect(qs, hasLength(5));
        for (final q in qs) {
          expect(q.options[q.answer], _ayahs[q.promptNumber]);
          expect(q.prompt, _ayahs[q.promptNumber - 1]);
          expect(q.options.toSet(), hasLength(q.options.length));
          expect(q.options, isNot(contains(q.prompt)));
          expect(q.options.every(_ayahs.contains), isTrue);
        }
        // بترتيب السورة.
        final nums = qs.map((q) => q.promptNumber).toList();
        expect(nums, [...nums]..sort());
      }
    });

    test('short surahs and repeated ayat stay safe', () {
      expect(buildNextAyahQuiz(['أ', 'ب']), isEmpty);
      final qs = buildNextAyahQuiz(['أ', 'ب', 'أ', 'ب'], seed: 1);
      for (final q in qs) {
        expect(q.options.where((o) => o == q.options[q.answer]), hasLength(1));
      }
    });

    test('pass mark is 80%', () {
      expect(nextAyahPassed(4, 5), isTrue);
      expect(nextAyahPassed(3, 5), isFalse);
      expect(nextAyahPassed(0, 0), isFalse);
    });
  });

  test('surahOf finds the memorization step', () {
    expect(surahOf(_hifz), 112);
    expect(surahOf(_adab), isNull);
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Widget app(Widget home, List<Override> overrides) => ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => _kid),
          selectedChildIdProvider.overrideWith((_) => _kid.id),
          ...overrides,
        ],
        child: MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: home),
        ),
      );

  testWidgets('review list shows due lessons, memorization ones as a quiz',
      (t) async {
    await t.pumpWidget(app(const ReviewTodayScreen(), [
      dueReviewProvider.overrideWith((_) async => ['q_ikhlas', 'adab_1']),
      lessonProvider
          .overrideWith((_, id) async => id == 'q_ikhlas' ? _hifz : _adab),
    ]));
    await settle(t);
    expect(find.byKey(const Key('review_item_0')), findsOneWidget);
    expect(find.byKey(const Key('review_item_1')), findsOneWidget);
    expect(find.text('لعبة «أكمل الآية»'), findsOneWidget);
    expect(find.text('أعد الدرس سريعًا'), findsOneWidget);
  });

  test('the card counts what waits', () {
    expect([
      for (final n in [1, 2, 5, 11]) reviewWaiting(n)
    ], [
      'درس واحد ينتظرك حتى لا تنساه',
      'درسان ينتظرانك حتى لا تنساهما',
      '5 دروس تنتظرك حتى لا تنساها',
      '11 درسًا تنتظرك حتى لا تنساها',
    ]);
  });

  testWidgets('nothing due: the card hides and the screen congratulates',
      (t) async {
    await t.pumpWidget(app(
        const Column(children: [
          ReviewTodayCard(),
          Expanded(child: ReviewTodayScreen())
        ]),
        [dueReviewProvider.overrideWith((_) async => const [])]));
    await settle(t);
    expect(find.byKey(const Key('open_review_today')), findsNothing);
    expect(find.byKey(const Key('review_all_done')), findsOneWidget);
  });

  Future<_MemReview> playQuiz(WidgetTester t, {required bool allRight}) async {
    final repo = _MemReview();
    await t.pumpWidget(app(const NextAyahQuizScreen(surah: 112, due: true), [
      surahProvider.overrideWith((_, __) async => _surah),
      reviewRepositoryProvider.overrideWithValue(repo),
      dueReviewProvider.overrideWith((_) async => const []),
    ]));
    await settle(t);
    for (var i = 0; i < 5; i++) {
      expect(find.byKey(const Key("quiz_counter")), findsOneWidget,
          reason: "q$i");
      final prompt = t.widget<Text>(find.byKey(const Key('quiz_prompt'))).data!;
      final n = _ayahs.indexWhere((a) => prompt.startsWith(a));
      final right = _ayahs[n + 1];
      final opts = [
        for (var j = 0; j < 3; j++)
          find.descendant(
              of: find.byKey(Key('quiz_option_$j')),
              matching: find.byType(Text))
      ];
      var pick = 0;
      for (var j = 0; j < 3; j++) {
        final text = t.widget<Text>(opts[j]).data;
        if ((text == right) == allRight) {
          pick = j;
          break;
        }
      }
      await t.tap(find.byKey(Key('quiz_option_$pick')));
      await settle(t);
      expect(find.byKey(const Key('quiz_feedback')), findsOneWidget);
      await t.tap(find.byKey(const Key('quiz_next')));
      await settle(t);
    }
    return repo;
  }

  testWidgets('a perfect quiz moves the surah up the review schedule',
      (t) async {
    final repo = await playQuiz(t, allRight: true);
    expect(find.text('5 من 5'), findsOneWidget);
    // كل دروس السورة، لا درس واحد: اللعبة نفسها لا تُعاد لكل درس منها.
    final (lessons, remembered) = repo.recorded.single;
    expect(remembered, isTrue);
    expect(lessons, containsAll(['bs_s001_q', 'bs_s002_q']));
    expect(lessons, hasLength(greaterThan(20)));
    // درس سورة أخرى يراجع الإخلاص في آخره ليس من دروسها.
    expect(lessons, isNot(contains('a2_s002_q')));
  });

  testWidgets('every mark of an ayah stays on its card', (t) async {
    await loadAppFont();
    // كلام عادي بخط المصحف: تنوين تحت ميم، وميمه الصغيرة تحتها، وعلامة وقف.
    const texts = ['نسيمٍ', 'نسيمٌۭ', 'كلمةٌ ۖ ثم كلمةٌ', 'نجومٍ', 'مزيجٌۭ'];
    final surah = Surah(number: 112, name: 'سورة للتجربة', ayahs: [
      for (final (i, text) in texts.indexed)
        Ayah(number: i + 1, numberInSurah: i + 1, text: text, audioUrl: ''),
    ]);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 1200);
    addTearDown(t.view.reset);
    for (final scale in const [1.0, 2.0]) {
      await t.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          selectedChildProvider.overrideWith((_) async => _kid),
          surahProvider.overrideWith((_, __) async => surah),
          reviewRepositoryProvider.overrideWithValue(_MemReview()),
          dueReviewProvider.overrideWith((_) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (c, page) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                  textDirection: TextDirection.rtl, child: page!)),
          home: const NextAyahQuizScreen(surah: 112),
        ),
      ));
      await settle(t);
      for (var i = 0; i < texts.length - 1; i++) {
        expect(find.byKey(const Key('quiz_prompt')), findsOneWidget);
        expect(await outsideCards(t), isEmpty, reason: '$i ×$scale');
        await t.tap(find.byKey(const Key('quiz_option_0')));
        await settle(t);
        expect(await outsideCards(t), isEmpty, reason: '$i ×$scale بعد');
        await t.tap(find.byKey(const Key('quiz_next')));
        await settle(t);
      }
    }
  });

  testWidgets('a weak quiz sends the surah back for tomorrow', (t) async {
    final repo = await playQuiz(t, allRight: false);
    expect(find.text('0 من 5'), findsOneWidget);
    expect(repo.recorded.single.$2, isFalse);
  });
}
