import 'dart:math';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/word_search.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/play/word_search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/app_font.dart';
import 'helpers/ink.dart';
import 'helpers/narrow_phone.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

Child _kid({required int age}) => Child(
    id: 5,
    nickname: 'سلمى',
    avatar: 'star',
    birthYear: DateTime.now().year - age,
    birthMonth: 1);

/// الاتجاه من أول الكلمة إلى آخرها.
(int, int) _way(WordPlace p) => (p.dr, p.dc);

void main() {
  group('word bank', () {
    test('every theme has enough words for every level, with 3D pictures', () {
      expect(wordThemes.map((t) => t.id).toSet(), hasLength(wordThemes.length));
      for (final t in wordThemes) {
        expect(emojiAsset(t.emoji), isNotNull, reason: t.id);
        expect(t.words.map((w) => w.word).toSet(), hasLength(t.words.length),
            reason: t.id);
        for (final l in SearchLevel.values) {
          // كلمات تكفي الشبكة وزيادة، فتتغيّر كلمات الموضوع من مرة لمرة.
          expect(t.words.where(l.fits).length, greaterThanOrEqualTo(l.count),
              reason: '${t.id} ${l.name}');
        }
        for (final w in t.words) {
          expect(emojiAsset(w.emoji), isNotNull, reason: '${t.id}: ${w.word}');
          expect(w.length, inInclusiveRange(3, 8), reason: w.word);
          for (final ch in w.letters) {
            expect(searchLetters, contains(ch), reason: '${w.word}: $ch');
          }
        }
      }
    });

    test('the grid letters are 28 letters, taa marbuta and alif hamza', () {
      expect(searchLetters.length, 30);
      expect(searchLetters.split('').toSet(), hasLength(30));
      for (final ch in ['ى', 'ء', 'ؤ', 'ئ', 'آ', 'إ']) {
        expect(searchLetters, isNot(contains(ch)));
      }
    });
  });

  group('puzzle', () {
    test('every word hides once, in its level\'s directions', () {
      final seen = <SearchLevel, Set<(int, int)>>{};
      for (final l in SearchLevel.values) {
        for (var seed = 0; seed < 60; seed++) {
          final p = WordSearchPuzzle.start(l, random: Random(seed));
          expect(p.size, l.size);
          expect(p.grid.every((r) => r.length == l.size), isTrue);
          expect(p.words, hasLength(l.count));
          expect(p.words.map((w) => w.word).toSet(), hasLength(l.count));
          for (var i = 0; i < p.words.length; i++) {
            final w = p.words[i];
            final at = p.places[i];
            expect(p.theme.words, contains(w));
            expect(l.fits(w), isTrue, reason: w.word);
            expect(l.ways, contains(_way(at)), reason: '${l.name} ${w.word}');
            (seen[l] ??= {}).add(_way(at));
            expect([for (final c in at.cells) p.letterAt(c)].join(), w.word);
            // لا تظهر في مكان آخر، ولا مقلوبة.
            expect(WordSearchPuzzle.occurrences(p.grid, w.word), 1,
                reason: '${l.name} seed $seed ${w.word}');
          }
          for (final row in p.grid) {
            for (final ch in row) {
              expect(searchLetters, contains(ch));
            }
          }
          // القائمة من الأقصر إلى الأطول.
          for (var i = 1; i < p.words.length; i++) {
            expect(
                p.words[i].length, greaterThanOrEqualTo(p.words[i - 1].length));
          }
        }
      }
      // كل اتجاه في المستوى يظهر فعلًا، ومنها المقلوب في الصعب.
      for (final l in SearchLevel.values) {
        expect(seen[l], l.ways.toSet(), reason: l.name);
      }
    });

    test('the same seed gives the same grid, and a new grid a new theme', () {
      final a = WordSearchPuzzle.start(SearchLevel.medium, random: Random(3));
      final b = WordSearchPuzzle.start(SearchLevel.medium, random: Random(3));
      expect(a.grid, b.grid);
      expect(a.theme.id, b.theme.id);
      for (var seed = 0; seed < 20; seed++) {
        final next = WordSearchPuzzle.start(SearchLevel.medium,
            avoid: {a.theme.id}, random: Random(seed));
        expect(next.theme.id, isNot(a.theme.id));
      }
    });

    test('a palindrome counts once, a word inside another is not paired', () {
      // «خوخ» تُقرأ من الجهتين وهي مكان واحد.
      expect(
          WordSearchPuzzle.occurrences([
            ['خ', 'و', 'خ'],
            ['ب', 'ب', 'ب'],
            ['ب', 'ب', 'ب'],
          ], 'خوخ'),
          1);
      expect(
          WordSearchPuzzle.occurrences([
            ['ب', 'ن', 'ي'],
            ['ي', 'ب', 'ب'],
            ['ن', 'ب', 'ب'],
          ], 'بني'),
          1);
      expect(
          WordSearchPuzzle.occurrences([
            ['ب', 'ن', 'ي'],
            ['ن', 'ت', 'ت'],
            ['ي', 'ت', 'ت'],
          ], 'بني'),
          2);
    });

    test('a straight line between two cells, or none', () {
      expect(searchLine((0, 0), (0, 3)), [(0, 0), (0, 1), (0, 2), (0, 3)]);
      expect(searchLine((2, 2), (0, 0)), [(2, 2), (1, 1), (0, 0)]);
      expect(searchLine((3, 0), (0, 3)), [(3, 0), (2, 1), (1, 2), (0, 3)]);
      expect(searchLine((0, 0), (1, 2)), isNull);
    });
  });

  group('game', () {
    WordSearchGame game() => WordSearchGame(
        WordSearchPuzzle.start(SearchLevel.hard, random: Random(11)));

    test('a word is found from either end, once', () {
      final g = game();
      final at = g.puzzle.places[2];
      expect(g.select(at.cells), (SearchPick.found, 2));
      expect(g.found[2], at.cells);
      expect(g.select(at.cells.reversed.toList()), (SearchPick.ignored, 2));
      final other = g.puzzle.places[3];
      expect(g.select(other.cells.reversed.toList()), (SearchPick.found, 3));
      // حرف واحد لا يُعدّ، وخط بلا كلمة خطأ.
      expect(g.select([other.first]), (SearchPick.ignored, null));
      expect(g.select(at.cells.sublist(0, 2)), (SearchPick.miss, null));
      expect(g.done, isFalse);
      for (var i = 0; i < g.puzzle.words.length; i++) {
        g.select(g.puzzle.places[i].cells);
      }
      expect(g.done, isTrue);
      expect(g.stars, 3);
    });

    test('hints light the next word\'s first letter and cost stars', () {
      final g = game();
      expect(g.canHint, isTrue);
      expect(g.hint(), 0);
      expect(g.stars, 2);
      g.select(g.puzzle.places[1].cells);
      // الكلمة التي وجدها لا يُلمَّح لها.
      expect(g.hint(), 2);
      expect(g.stars, 2);
      expect(g.hint(), 3);
      expect(g.stars, 1);
      expect(WordSearchGame.starsFor(0), 3);
      expect(WordSearchGame.starsFor(1), 2);
      expect(WordSearchGame.starsFor(2), 2);
      expect(WordSearchGame.starsFor(3), 1);
      while (g.hint() != null) {}
      expect(g.canHint, isFalse);
    });
  });

  group('book', () {
    test('keeps the best stars of each level', () {
      var b = const WordSearchBook();
      b = b.record(SearchLevel.easy, 2).record(SearchLevel.easy, 1);
      expect(b.starsOf(SearchLevel.easy), 2);
      b = b.record(SearchLevel.hard, 3);
      final back = WordSearchBook.decode(b.encode());
      expect(back.starsOf(SearchLevel.easy), 2);
      expect(back.starsOf(SearchLevel.medium), 0);
      expect(back.starsOf(SearchLevel.hard), 3);
      expect(WordSearchBook.decode('{').best, isEmpty);
      expect(WordSearchBook.decode('{"s":{"easy":7,"x":2}}').best, isEmpty);
      expect(WordSearchBook.key(5), 'wordsearch_5');
    });

    test('the first level follows the age', () {
      expect(searchLevelFor(AgeBand.nashia), SearchLevel.easy);
      expect(searchLevelFor(AgeBand.murahiqun), SearchLevel.medium);
      expect(searchLevelFor(null), SearchLevel.easy);
    });
  });

  group('screen', () {
    setUpAll(loadAppFont);

    Future<_MemSettings> open(WidgetTester t,
        {required int age,
        Size size = const Size(1080, 2340),
        int seed = 1,
        double bigger = 1}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = _kid(age: age);
      final s = _MemSettings();
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: WordSearchScreen(seed: seed)),
          builder: (context, page) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: AppTextScaler(TextScaler.linear(bigger))),
              child: page!),
        ),
      ));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      return s;
    }

    Offset at(WidgetTester t, (int, int) c) =>
        t.getCenter(find.byKey(Key('ws_cell_${c.$1}_${c.$2}')));

    /// يسحب الإصبع من أول حرف إلى آخره على مهل.
    Future<void> swipe(WidgetTester t, (int, int) from, (int, int) to) async {
      final a = at(t, from), b = at(t, to);
      final g = await t.startGesture(a);
      await t.pump();
      for (var i = 1; i <= 8; i++) {
        await g.moveTo(Offset.lerp(a, b, i / 8)!);
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.pump(const Duration(milliseconds: 100));
    }

    bool found(WidgetTester t, int i) =>
        find.byKey(ValueKey('ws_chip_${i}_true')).evaluate().isNotEmpty;

    // الهمزة فوق الألف أعلى ما في كلمات اللعبة، ولا تأتي في كل شبكة.
    testWidgets('a hamza stays inside its card in the largest text', (t) async {
      final seed = [for (var i = 0; i < 99; i++) i].firstWhere((i) =>
          WordSearchPuzzle.start(SearchLevel.easy, random: Random(i))
              .words
              .any((w) => w.word.contains('أ')));
      await open(t, age: 9, seed: seed, bigger: 2);
      expect(find.textContaining('أ'), findsWidgets);
      expect(await outsideCards(t), isEmpty);
    });

    testWidgets('a 9-year-old swipes every word of an easy grid', (t) async {
      final s = await open(t, age: 9);
      final p = WordSearchPuzzle.start(SearchLevel.easy, random: Random(1));
      expect(find.text('الكلمات المخفية'), findsOneWidget);
      expect(find.text(p.theme.title), findsOneWidget);
      for (final w in p.words) {
        expect(find.text(w.word), findsOneWidget);
      }
      // الشبكة من اليمين: أول خانة في الصف أقصى اليمين.
      expect(at(t, (0, 0)).dx, greaterThan(at(t, (0, 1)).dx));
      expect(at(t, (1, 0)).dy, greaterThan(at(t, (0, 0)).dy));

      // سحب على خط بلا كلمة: لا شيء يتلوّن.
      final first = p.places.first;
      await swipe(t, first.cells[0], first.cells[1]);
      expect(found(t, 0), isFalse);
      await t.pump(const Duration(milliseconds: 500));

      for (var i = 0; i < p.words.length; i++) {
        final place = p.places[i];
        // الكلمة الأخيرة من آخرها إلى أولها: تُقبل من الجهتين.
        if (i == p.words.length - 1) {
          await swipe(t, place.last, place.first);
        } else {
          await swipe(t, place.first, place.last);
        }
        expect(found(t, i), isTrue, reason: p.words[i].word);
      }
      expect(find.byKey(const Key('ws_done')), findsOneWidget);
      expect(find.byKey(const Key('ws_how')), findsNothing);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('confetti')), findsOneWidget);
      expect(
          WordSearchBook.decode(s.data[WordSearchBook.key(5)])
              .starsOf(SearchLevel.easy),
          3);

      await fitsNarrowPhone(t, 'ws_done');
      // مستوى أصعب: شبكة 8×8 وست كلمات.
      await t.tap(find.byKey(const Key('ws_harder')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('ws_cell_7_7')), findsOneWidget);
      expect(find.byKey(const Key('ws_cell_8_8')), findsNothing);
      expect(find.byKey(const Key('ws_done')), findsNothing);
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('tap the first letter then the last; a hint lights a letter',
        (t) async {
      final s = await open(t, age: 13);
      // المراهق يبدأ من المتوسط.
      final p = WordSearchPuzzle.start(SearchLevel.medium, random: Random(1));
      expect(find.byKey(const Key('ws_cell_7_7')), findsOneWidget);
      expect(find.text(p.theme.title), findsOneWidget);

      await t.tap(find.byKey(const Key('ws_hint')));
      await t.pump(const Duration(milliseconds: 100));
      for (var i = 0; i < p.words.length; i++) {
        final place = p.places[i];
        await t.tap(
            find.byKey(Key('ws_cell_${place.first.$1}_${place.first.$2}')));
        await t.pump(const Duration(milliseconds: 50));
        await t
            .tap(find.byKey(Key('ws_cell_${place.last.$1}_${place.last.$2}')));
        await t.pump(const Duration(milliseconds: 100));
        expect(found(t, i), isTrue, reason: p.words[i].word);
      }
      expect(find.byKey(const Key('ws_done')), findsOneWidget);
      // تلميح واحد: نجمتان.
      expect(
          WordSearchBook.decode(s.data[WordSearchBook.key(5)])
              .starsOf(SearchLevel.medium),
          2);
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('the grid fits a small phone', (t) async {
      await open(t, age: 13, size: const Size(960, 1704));
      await t.tap(find.byKey(const Key('ws_level_hard')));
      await t.pump(const Duration(milliseconds: 100));
      final board = t.getRect(find.byKey(const Key('ws_board')));
      expect(board.width, greaterThan(220));
      expect(board.right, lessThanOrEqualTo(320));
      expect(board.bottom, lessThanOrEqualTo(568));
      expect(find.byKey(const Key('ws_cell_9_9')), findsOneWidget);
      // كل الكلمات الثماني ظاهرة فوق الشبكة.
      for (var i = 0; i < 8; i++) {
        expect(t.getRect(find.byKey(Key('ws_word_$i'))).bottom,
            lessThanOrEqualTo(board.top));
      }
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 1));
    });

    // الهاتف الصغير وأضيق هاتف، وحدهما وتحت شريطي أندرويد، وأضيق خانة في كل منها.
    for (final (size, bigger, least) in [
      (const Size(360, 640), 1.3, 27),
      (const Size(360, 640), 2.0, 24),
      (const Size(360, 568), 2.0, 23),
      (const Size(320, 568), 1.3, 24),
      (const Size(320, 568), 2.0, 23),
      (const Size(320, 496), 1.0, 22),
      (const Size(320, 496), 2.0, 16),
    ]) {
      testWidgets('a finger finds each letter at $size, text $bigger',
          (t) async {
        for (var seed = 0; seed < 6; seed++) {
          await t.pumpWidget(const SizedBox());
          await open(t, age: 9, size: size * 3, seed: seed, bigger: bigger);
          for (final l in SearchLevel.values) {
            await t.tap(find.byKey(Key('ws_level_${l.name}')));
            await t.pump(const Duration(milliseconds: 100));
            expect(t.takeException(), isNull);
            final cell =
                t.getSize(find.byKey(const Key('ws_cell_0_0'))).shortestSide;
            expect(cell, greaterThanOrEqualTo(least),
                reason: '${l.name}، $seed');
            // كل خانة كاملة داخل إطار الشبكة.
            final board = t.getRect(find.byKey(const Key('ws_board')));
            for (final c in ['0_0', '${l.size - 1}_${l.size - 1}']) {
              expect(
                  board.inflate(0.1).expandToInclude(
                      t.getRect(find.byKey(Key('ws_cell_$c')))),
                  board.inflate(0.1),
                  reason: '${l.name}، $c');
            }
          }
        }
        await t.pump(const Duration(seconds: 1));
      });
    }

    // سحبة تبدأ من حافة الشاشة يأخذها الهاتف «رجوعًا»: 24 على أندرويد، وحتى 40
    // لمن زاد حساسيتها. والكلمة تبدأ من أول عمود في اليمين.
    for (final back in [24.0, 40.0]) {
      testWidgets('no letter lies where a swipe goes back: $back', (t) async {
        t.view.systemGestureInsets =
            FakeViewPadding(left: back * 3, right: back * 3);
        await open(t, age: 9, size: const Size(360, 640) * 3);
        for (final l in SearchLevel.values) {
          await t.tap(find.byKey(Key('ws_level_${l.name}')));
          await t.pump(const Duration(milliseconds: 100));
          final last = l.size - 1;
          expect(t.getRect(find.byKey(const Key('ws_cell_0_0'))).right,
              lessThanOrEqualTo(360 - back));
          expect(t.getRect(find.byKey(Key('ws_cell_0_$last'))).left,
              greaterThanOrEqualTo(back));
        }
        await t.pump(const Duration(seconds: 1));
      });
    }

    testWidgets('where words fill one line, those still hidden come first',
        (t) async {
      await open(t, age: 13, size: const Size(320, 496) * 3);
      final p = WordSearchPuzzle.start(SearchLevel.medium, random: Random(1));
      Rect chip(int i) => t.getRect(find.byKey(Key('ws_word_$i')));
      for (var i = 1; i < p.words.length; i++) {
        expect(chip(i).top, chip(0).top);
        expect(chip(i).right, lessThan(chip(i - 1).left));
      }
      expect(chip(0).right, lessThanOrEqualTo(320));
      expect(chip(p.words.length - 1).left, lessThan(0));
      await swipe(t, p.places[0].first, p.places[0].last);
      expect(found(t, 0), isTrue);
      expect(chip(1).right, greaterThan(300));
      expect(chip(0).right, lessThan(chip(p.words.length - 1).left));
      // وبقية القائمة يسحبها بإصبعه.
      await t.drag(find.byKey(const Key('ws_word_2')), const Offset(700, 0));
      await t.pump(const Duration(seconds: 1));
      expect(chip(0).left, greaterThanOrEqualTo(0));
    });

    testWidgets('the grid stays in its place while words are found', (t) async {
      for (var seed = 0; seed < 6; seed++) {
        await t.pumpWidget(const SizedBox());
        await open(t, age: 13, size: const Size(320, 568) * 3, seed: seed);
        await t.tap(find.byKey(const Key('ws_level_hard')));
        await t.pump(const Duration(milliseconds: 100));
        Rect board() => t.getRect(find.byKey(const Key('ws_board')));
        final before = board();
        // الشبكة نفسها: فُتحت الصفحة بالمتوسط، ثم اختار الصعب.
        final same = Random(seed);
        final first =
            WordSearchPuzzle.start(SearchLevel.medium, random: same).theme.id;
        final p = WordSearchPuzzle.start(SearchLevel.hard,
            avoid: {first}, random: same);
        // كل كلمة إلا الأخيرة: بعدها تأتي لوحة النجوم.
        for (var i = 0; i < p.words.length - 1; i++) {
          await swipe(t, p.places[i].first, p.places[i].last);
          expect(found(t, i), isTrue, reason: p.words[i].word);
          expect(board(), before, reason: '${p.theme.title}، بعد ${i + 1}');
        }
      }
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('the name of the grid never touches the count beside it',
        (t) async {
      final names = <String>{};
      for (var seed = 0; seed < 40; seed++) {
        await t.pumpWidget(const SizedBox());
        await open(t,
            age: 9, size: const Size(320, 568) * 3, seed: seed, bigger: 2);
        final name = find.byKey(const Key('ws_theme'));
        if (!names.add(t.widget<Text>(name).data!)) continue;
        expect(
            t.getRect(name).left -
                t.getRect(find.byKey(const Key('ws_count'))).right,
            greaterThanOrEqualTo(8),
            reason: names.last);
      }
      expect(names.length, greaterThan(5));
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('the arabic section opens it for ages 8 to 14 only', (t) async {
      for (final age in [7, 10, 13]) {
        final band = bandForAge(age);
        final router = GoRouter(routes: [
          GoRoute(
              path: '/',
              builder: (_, __) =>
                  const SectionScreen(sectionId: SectionIds.arabic)),
          GoRoute(
              path: '/word-search',
              builder: (_, __) => const Scaffold(body: Text('search page'))),
        ]);
        await t.pumpWidget(ProviderScope(
          key: ValueKey(age),
          overrides: [
            selectedChildProvider.overrideWith((_) async => _kid(age: age)),
            sectionLessonsProvider((section: SectionIds.arabic, band: band))
                .overrideWith((_) async => [
                      Lesson.fromJson({
                        'id': 'x_$age',
                        'title': 'درس',
                        'icon': '📖',
                        'section': SectionIds.arabic,
                        'band': band.name,
                        'source_type': 'educational',
                        'steps': [
                          {'type': 'listen'}
                        ],
                      }),
                    ]),
          ],
          child: MaterialApp.router(routerConfig: router),
        ));
        await t.pumpAndSettle();
        final tile = find.byKey(const Key('open_wordsearch'));
        if (band == AgeBand.atfal) {
          expect(tile, findsNothing, reason: 'age $age');
          continue;
        }
        expect(tile, findsOneWidget, reason: 'age $age');
        expect(find.text('الكلمات\nالمخفية'), findsOneWidget);
        // في صف واحد مع «رتّب الجملة»، والدرس الأول ظاهر تحته.
        expect(t.getRect(tile).top,
            t.getRect(find.byKey(const Key('open_sentences'))).top);
        expect(t.getRect(find.text('درس')).bottom,
            lessThan(t.view.physicalSize.height / t.view.devicePixelRatio));
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(find.text('search page'), findsOneWidget);
      }
    });
  });
}
