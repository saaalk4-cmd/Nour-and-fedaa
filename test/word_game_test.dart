import 'dart:io';
import 'dart:math';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:buraq/domain/word_builder.dart';
import 'package:buraq/features/home/play_corner.dart';
import 'package:buraq/features/play/word_screen.dart';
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

/// يسجّل ما شُغّل من أصوات بدل تشغيلها.
class _Audio implements LessonAudio {
  final played = <String>[];
  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}

Child _kid({int birthYear = 2020}) => Child(
    id: 5,
    nickname: 'سلمى',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1);

/// يركّب الكلمة الحالية بلمس حروفها بالترتيب.
void _spell(WordRound r) {
  while (!r.wordDone) {
    final want = r.current.letters[r.filled];
    final t = r.tiles.firstWhere((t) => !t.used && t.letter == want);
    r.tap(t.id);
  }
}

void main() {
  group('picture words', () {
    test('every word is the curriculum word, with its picture and sound', () {
      expect(pictureWords, hasLength(28));
      expect(pictureWords.map((w) => w.word).toSet(), hasLength(28));
      // كل حرف من الثمانية والعشرين له كلمته.
      expect(pictureWords.map((w) => w.soundOf).toSet(), arabicLetters.toSet());
      for (final w in pictureWords) {
        expect(w.emoji, isNotEmpty);
        expect(w.word, isNot(contains(RegExp('[ً-ْ]'))));
        expect(w.letters.length, inInclusiveRange(2, 5), reason: w.word);
        // الكلمة تبدأ بحرف صوتها (الألف هنا همزة: أرنب).
        expect(w.word[0], w.soundOf == 'ا' ? 'أ' : w.soundOf, reason: w.word);
        expect(File(w.clip!).existsSync(), isTrue, reason: w.word);
      }
    });

    test('each level has enough words of its length', () {
      for (final l in WordLevel.values) {
        final pool = pictureWords.where(l.fits).toList();
        expect(pool.length, greaterThanOrEqualTo(WordRound.perRound * 2),
            reason: '$l');
      }
      expect(pictureWords.where(WordLevel.easy.fits).map((w) => w.word),
          containsAll(['دب', 'يد', 'قمر', 'بطة']));
      expect(pictureWords.where(WordLevel.medium.fits).map((w) => w.word),
          isNot(contains('فراشة')));
      expect(pictureWords.where(WordLevel.hard.fits).map((w) => w.word),
          containsAll(['فراشة', 'طائرة', 'تفاح']));
    });
  });

  group('word round', () {
    test('letters go in order; a wrong letter counts once', () {
      final r = WordRound(
          level: WordLevel.medium,
          words: [pictureWords.firstWhere((w) => w.word == 'تفاح')],
          random: Random(1),
          shuffle: false);
      expect(r.tiles.map((t) => t.letter).take(4).join(), 'تفاح');
      expect(r.tiles, hasLength(5));
      final extra = r.tiles.last;
      expect('تفاح'.split(''), isNot(contains(extra.letter)));
      // ف قبل ت خطأ، والحرف الزائد خطأ، وكل منهما يُحسب مرة.
      expect(r.tap(r.tiles[1].id), TileResult.wrong);
      expect(r.tap(r.tiles[1].id), TileResult.wrong);
      expect(r.tap(extra.id), TileResult.wrong);
      expect(r.misses, 2);
      expect(r.tap(r.tiles[0].id), TileResult.right);
      expect(r.tap(r.tiles[0].id), TileResult.ignored);
      expect(r.filled, 1);
      expect(r.tap(r.tiles[1].id), TileResult.right);
      expect(r.tap(r.tiles[2].id), TileResult.right);
      expect(r.tap(r.tiles[3].id), TileResult.word);
      expect(r.wordDone, isTrue);
      expect(r.done, isTrue);
      expect(r.tap(extra.id), TileResult.ignored);
      expect(r.stars, 2);
    });

    test('a round is five words, and stars follow the mistakes', () {
      final r = WordRound.start(WordLevel.easy, random: Random(3));
      expect(r.words, hasLength(WordRound.perRound));
      expect(r.words.map((w) => w.word).toSet(), hasLength(5));
      for (var i = 0; i < 5; i++) {
        expect(r.solved, i);
        _spell(r);
        expect(r.solved, i + 1);
        r.next();
      }
      expect(r.done, isTrue);
      expect(r.index, 4);
      expect(r.stars, 3);
      expect([
        for (final m in [0, 1, 2, 4, 5, 9]) WordRound.starsFor(m)
      ], [
        3,
        3,
        2,
        2,
        1,
        1
      ]);
    });

    test('easy has no extra letters; hard adds look-alikes', () {
      for (var seed = 0; seed < 10; seed++) {
        final e = WordRound.start(WordLevel.easy, random: Random(seed));
        expect(e.tiles.length, e.current.letters.length);
      }
      final h = WordRound(
          level: WordLevel.hard,
          words: [pictureWords.firstWhere((w) => w.word == 'فراشة')],
          random: Random(2));
      final extra = [
        for (final t in h.tiles) t.letter,
      ]..removeWhere('فراشة'.split('').contains);
      expect(extra, hasLength(2));
      // فراشة: ف ← ق، ر ← ز، ش ← س، ة ← ه ت.
      for (final x in extra) {
        expect(['ق', 'ز', 'س', 'ه', 'ت'], contains(x));
      }
    });

    test('a new round avoids the words just played', () {
      final first = WordRound.start(WordLevel.easy, random: Random(4));
      final words = first.words.map((w) => w.word).toSet();
      final second =
          WordRound.start(WordLevel.easy, avoid: words, random: Random(5));
      expect(
          second.words.map((w) => w.word).toSet().intersection(words), isEmpty);
    });

    test('best stars per level are kept and broken data is ignored', () {
      var b = const WordBook();
      b = b.record(WordLevel.easy, 2).record(WordLevel.easy, 1);
      b = b.record(WordLevel.hard, 3);
      final back = WordBook.decode(b.encode());
      expect(back.starsOf(WordLevel.easy), 2);
      expect(back.starsOf(WordLevel.medium), 0);
      expect(back.starsOf(WordLevel.hard), 3);
      for (final bad in [null, '{', '[]', '{"s":{"easy":9,"x":2}}']) {
        expect(WordBook.decode(bad).best, isEmpty, reason: '$bad');
      }
      expect(WordBook.key(5), 'words_5');
    });
  });

  group('word screen', () {
    setUpAll(loadAppFont);

    late _Audio audio;

    Future<_MemSettings> open(WidgetTester t,
        {Child? kid, double bigger = 1}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = kid ?? _kid();
      final s = _MemSettings();
      audio = _Audio();
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
          lessonAudioProvider.overrideWithValue(audio),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Directionality(
              textDirection: TextDirection.rtl, child: WordGameScreen(seed: 1)),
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

    /// الحروف مرتبة في الاختبار (بلا خلط): حروف الكلمة أولًا ثم الزائدة.
    Future<void> spell(WidgetTester t, int letters) async {
      for (var i = 0; i < letters; i++) {
        await t.tap(find.byKey(Key('word_tile_$i')));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    int slots() => find
        .byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('word_slot_'))
        .evaluate()
        .length;

    for (final bigger in [1.0, 2.0]) {
      testWidgets('a finished word keeps its marks inside its card (x$bigger)',
          (t) async {
        await open(t, bigger: bigger);
        await t.tap(find.byKey(const Key('word_level_medium')));
        await t.pump(const Duration(milliseconds: 100));
        for (var w = 0; w < 5; w++) {
          await spell(t, slots());
          // حتى تكبر البطاقة إلى حجمها.
          await t.pump(const Duration(milliseconds: 600));
          expect(find.byKey(const Key('word_solved')), findsOneWidget);
          expect(await outsideCards(t), isEmpty);
          if (w < 4) {
            await t.tap(find.byKey(const Key('word_next')));
            await t.pump(const Duration(milliseconds: 100));
          }
        }
        await t.pump(const Duration(seconds: 1));
      });
    }

    testWidgets('a 6-year-old builds five words and wins three stars',
        (t) async {
      final s = await open(t);
      expect(find.text('ركّب اسم الصورة'), findsOneWidget);
      for (var w = 0; w < 5; w++) {
        final n = slots();
        expect(n, inInclusiveRange(2, 3), reason: 'easy words are short');
        await spell(t, n);
        expect(find.byKey(const Key('word_solved')), findsOneWidget);
        // الكلمة تُسمع حين تكتمل.
        expect(audio.played, hasLength(w + 1));
        if (w < 4) {
          await t.tap(find.byKey(const Key('word_next')));
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('word_done')), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsOneWidget);
      expect(
          WordBook.decode(s.data[WordBook.key(5)]).starsOf(WordLevel.easy), 3);

      await fitsNarrowPhone(t, 'word_done');
      // مستوى أصعب: كلمات من أربعة حروف ومعها حرف زائد.
      await t.tap(find.byKey(const Key('word_harder')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('word_done')), findsNothing);
      expect(slots(), 4);
      expect(find.byKey(const Key('word_tile_4')), findsOneWidget);
    });

    testWidgets('a wrong letter only shakes, and the speaker says the word',
        (t) async {
      final semantics = t.ensureSemantics();
      await open(t, kid: _kid(birthYear: DateTime.now().year - 9));
      // ٩ سنوات: كلمات من أربعة حروف، والحرف الخامس زائد.
      expect(slots(), 4);
      await t.tap(find.byKey(const Key('word_tile_4')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('word_tile_4')), findsOneWidget);
      expect(find.bySemanticsLabel('ركّبت 0 من 5'), findsOneWidget);
      expect(audio.played, isEmpty);
      await t.tap(find.byKey(const Key('word_speak')));
      await t.pump(const Duration(milliseconds: 100));
      expect(audio.played, hasLength(1));
      await spell(t, 4);
      expect(find.bySemanticsLabel('ركّبت 1 من 5'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500));
      semantics.dispose();
    });

    testWidgets('the play corner has the words for readers only', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      var words = true;
      late StateSetter set;
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(
                  body: StatefulBuilder(builder: (context, s) {
                    set = s;
                    return SingleChildScrollView(
                        child: PlayCorner(words: words));
                  }),
                )),
        GoRoute(
            path: '/words',
            builder: (_, __) => const Scaffold(body: Text('words page'))),
      ]);
      await t.pumpWidget(MaterialApp.router(routerConfig: router));
      await t.pump();
      expect(find.byKey(const Key('open_words')), findsOneWidget);
      set(() => words = false);
      await t.pump();
      expect(find.byKey(const Key('open_words')), findsNothing);
      set(() => words = true);
      await t.pump();
      await t.tap(find.byKey(const Key('open_words')));
      await t.pumpAndSettle();
      expect(find.text('words page'), findsOneWidget);
    });
  });
}
