import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/core/widgets/read_along_text.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/sentence_builder.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/play/sentence_screen.dart';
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

/// يسجّل ما شُغّل من أصوات، ويعلن موضع التشغيل حين يطلبه الاختبار.
class _Audio implements LessonAudio, AudioProgress {
  final played = <String>[];
  final _position = StreamController<Duration>.broadcast();
  Completer<void>? _clip;

  @override
  Stream<Duration> get position => _position.stream;

  void at(int ms) => _position.add(Duration(milliseconds: ms));

  /// ينتهي المقطع الجاري.
  void finish() {
    _clip?.complete();
    _clip = null;
  }

  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) {
    played.add(path);
    _clip?.complete();
    return (_clip = Completer<void>()).future;
  }

  @override
  Future<void> stop() async => finish();
}

final _bank = SentenceBank.parse(
    File('assets/content/sentences.json').readAsStringSync());

ArabicSentence _s(String id) => _bank.sentences.firstWhere((s) => s.id == id);

Child _kid({required int age}) => Child(
    id: 5,
    nickname: 'سلمى',
    avatar: 'star',
    birthYear: DateTime.now().year - age,
    birthMonth: 1);

/// يرتّب الجملة الحالية بترتيبها الأول.
void _solve(SentenceRound r) {
  for (final w in r.current.words) {
    final t = r.tiles.firstWhere((t) => !t.used && t.word == w);
    r.tap(t.id);
  }
}

final _harakah = RegExp('[ً-ْ]');

void main() {
  group('sentence bank', () {
    test('every level has as many voiced sentences, with 3D pictures', () {
      expect(_bank.sentences.map((s) => s.id).toSet(),
          hasLength(_bank.sentences.length));
      // ٢٤ جملة لكل مستوى: خمس في الدور، فتتغيّر الجمل من دور لدور.
      for (final l in SentenceLevel.values) {
        expect(_bank.of(l), hasLength(24), reason: '$l');
      }
      for (final s in _bank.sentences) {
        expect(emojiAsset(s.emoji), isNotNull, reason: s.id);
        expect(s.audio, 'assets/audio/sentences/${s.id}.mp3');
        expect(File(s.audio!).existsSync(), isTrue, reason: s.id);
        expect(s.audioMarks, hasLength(s.words.length), reason: s.id);
        expect(s.audioMarks!.first, 0, reason: s.id);
      }
    });

    test('every word is fully voweled and every card reads differently', () {
      for (final s in _bank.sentences) {
        final all = [...s.orders.expand((o) => o), ...s.extras];
        for (final w in all) {
          expect(_harakah.hasMatch(w), isTrue, reason: '${s.id}: $w');
        }
        // بطاقتان بكلمتين مختلفتين لا تتشابهان بلا تشكيل.
        final cards = s.tileWords.toSet();
        expect(cards.map(withoutHarakat).toSet(), hasLength(cards.length),
            reason: s.id);
      }
    });

    test('each level has its sentence length, odd word and rule', () {
      for (final s in _bank.of(SentenceLevel.easy)) {
        expect(s.words, hasLength(3), reason: s.id);
        expect(s.extras, isEmpty, reason: s.id);
        expect(s.tileWords, hasLength(3), reason: s.id);
        expect(s.tip, isNull, reason: s.id);
      }
      for (final s in _bank.of(SentenceLevel.medium)) {
        expect(s.words.length, inInclusiveRange(4, 5), reason: s.id);
        expect(s.extras, hasLength(1), reason: s.id);
        expect(s.tileWords, hasLength(s.words.length + 1), reason: s.id);
        expect(s.tip, isNotNull, reason: s.id);
      }
      for (final s in _bank.of(SentenceLevel.hard)) {
        expect(s.words.length, inInclusiveRange(4, 6), reason: s.id);
        // كلمة لا تصلح في ترتيب واحد على الأقل: زائدة، أو فعل الترتيب الآخر.
        expect(s.tileWords.length, greaterThan(s.words.length), reason: s.id);
        expect(s.tip, isNotNull, reason: s.id);
      }
    });

    test('everyday language only: no religious text in the game', () {
      const religious = [
        'الله',
        'اللَّه',
        'ﷺ',
        'نبي',
        'رسول',
        'قرآن',
        'صلاة',
        'مسجد',
        'دعاء',
        'سورة',
        'آية',
      ];
      for (final s in _bank.sentences) {
        final all = withoutHarakat(
            [s.text, ...s.alts, ...s.extras, s.tip ?? ''].join(' '));
        for (final r in religious) {
          expect(all.contains(withoutHarakat(r)), isFalse,
              reason: '${s.id}: $r');
        }
      }
    });

    test('a broken bank is refused', () {
      expect(
          () => ArabicSentence(
              id: 'x',
              level: SentenceLevel.easy,
              emoji: '🐱',
              text: 'أ ب ج',
              alts: ['أ ب']),
          throwsFormatException);
      expect(
          () => ArabicSentence(
              id: 'x',
              level: SentenceLevel.medium,
              emoji: '🐱',
              text: 'أ ب ج',
              extras: ['ب']),
          throwsFormatException);
      expect(
          () => ArabicSentence.fromJson({
                'id': 'x',
                'level': 'easy',
                'emoji': '🐱',
                'text': 'أ ب ج',
                'audio': 'a.mp3',
                'audio_marks': [0, 300],
              }),
          throwsFormatException);
    });
  });

  group('sentence round', () {
    test('words go in order; a wrong word counts once', () {
      final r = SentenceRound(
          level: SentenceLevel.medium,
          sentences: [_s('m_flower')],
          shuffle: false);
      // الزهرة الصفراء جميلة جدًا، والزائدة «الأصفر».
      expect(r.tiles.map((t) => withoutHarakat(t.word)),
          ['الزهرة', 'الصفراء', 'جميلة', 'جدا', 'الأصفر']);
      expect(r.tap(1), SentenceTap.wrong);
      expect(r.tap(1), SentenceTap.wrong);
      expect(r.tap(4), SentenceTap.wrong);
      expect(r.misses, 2);
      expect(r.tap(0), SentenceTap.right);
      expect(r.tap(0), SentenceTap.ignored);
      expect(r.tap(4), SentenceTap.wrong);
      expect(r.misses, 2);
      expect(r.tap(1), SentenceTap.right);
      expect(r.tap(2), SentenceTap.right);
      expect(r.tap(3), SentenceTap.sentence);
      expect(r.sentenceDone, isTrue);
      expect(r.done, isTrue);
      expect(r.matched, 0);
      expect(r.tap(4), SentenceTap.ignored);
      expect(r.stars, 2);
    });

    test('the other correct order is accepted, with its own verb', () {
      final r = SentenceRound(
          level: SentenceLevel.hard, sentences: [_s('h_play')], shuffle: false);
      String card(int i) => withoutHarakat(r.tiles[i].word);
      expect([for (var i = 0; i < r.tiles.length; i++) card(i)],
          ['الأولاد', 'يلعبون', 'الكرة', 'في', 'الحديقة', 'يلعب']);
      // «يلعبون» لا تبدأ الجملة، و«يلعب» تبدؤها: يلعبُ الأولادُ...
      expect(r.tap(1), SentenceTap.wrong);
      expect(r.tap(5), SentenceTap.right);
      expect(r.tap(0), SentenceTap.right);
      // بعد «يلعب الأولاد» لا مكان لـ«يلعبون».
      expect(r.tap(1), SentenceTap.wrong);
      expect(r.misses, 1);
      for (final i in [2, 3]) {
        expect(r.tap(i), SentenceTap.right);
      }
      expect(r.tap(4), SentenceTap.sentence);
      expect(r.matched, 1);
      expect(r.built.map(withoutHarakat).join(' '),
          'يلعب الأولاد الكرة في الحديقة');

      // والترتيب الأول بفعله: الأولاد يلعبون، لا «يلعب».
      final s = SentenceRound(
          level: SentenceLevel.hard, sentences: [_s('h_play')], shuffle: false);
      expect(s.tap(0), SentenceTap.right);
      expect(s.tap(5), SentenceTap.wrong);
      expect(s.tap(1), SentenceTap.right);
    });

    test('after two wrong taps in one place, the right word is shown', () {
      final r = SentenceRound(
          level: SentenceLevel.easy, sentences: [_s('e_cat')], shuffle: false);
      expect(r.hint, isNull);
      // «الحليب» لا يبدأ الجملة، والقطّ والشرب يبدآنها (بترتيبين).
      expect(r.tap(2), SentenceTap.wrong);
      expect(r.hint, isNull);
      expect(r.tap(2), SentenceTap.wrong);
      expect(r.misses, 1);
      expect(r.hint, 0);
      expect(r.tap(1), SentenceTap.right);
      expect(r.hint, isNull);
      expect(r.tap(2), SentenceTap.wrong);
      expect(r.tap(2), SentenceTap.wrong);
      expect(r.hint, 0, reason: 'يشرب القط الحليب');
    });

    test('a round is five sentences, and stars follow the mistakes', () {
      final r =
          SentenceRound.start(_bank, SentenceLevel.hard, random: Random(3));
      expect(r.sentences, hasLength(SentenceRound.perRound));
      expect(r.sentences.map((s) => s.id).toSet(), hasLength(5));
      for (var i = 0; i < 5; i++) {
        expect(r.solved, i);
        _solve(r);
        expect(r.matched, 0);
        expect(r.solved, i + 1);
        r.next();
      }
      expect(r.done, isTrue);
      expect(r.stars, 3);
      expect([
        for (final m in [0, 1, 2, 4, 5, 9]) SentenceRound.starsFor(m)
      ], [
        3,
        3,
        2,
        2,
        1,
        1
      ]);
    });

    test('shuffled cards never start as a correct sentence', () {
      for (var seed = 0; seed < 40; seed++) {
        for (final l in SentenceLevel.values) {
          final r = SentenceRound.start(_bank, l, random: Random(seed));
          for (var i = 0; i < 5; i++) {
            final shown = [for (final t in r.tiles) t.word];
            for (final o in r.current.orders) {
              expect(shown.take(o.length).toList(), isNot(o),
                  reason: '${r.current.id} seed $seed');
            }
            _solve(r);
            r.next();
          }
        }
      }
    });

    test('a new round avoids the sentences just played', () {
      final first =
          SentenceRound.start(_bank, SentenceLevel.easy, random: Random(4));
      final ids = first.sentences.map((s) => s.id).toSet();
      final second = SentenceRound.start(_bank, SentenceLevel.easy,
          avoid: ids, random: Random(5));
      expect(
          second.sentences.map((s) => s.id).toSet().intersection(ids), isEmpty);
    });

    test('best stars per level are kept and broken data is ignored', () {
      var b = const SentenceBook();
      b = b.record(SentenceLevel.easy, 2).record(SentenceLevel.easy, 1);
      b = b.record(SentenceLevel.hard, 3);
      final back = SentenceBook.decode(b.encode());
      expect(back.starsOf(SentenceLevel.easy), 2);
      expect(back.starsOf(SentenceLevel.medium), 0);
      expect(back.starsOf(SentenceLevel.hard), 3);
      for (final bad in [null, '{', '[]', '{"s":{"easy":9,"x":2}}']) {
        expect(SentenceBook.decode(bad).best, isEmpty, reason: '$bad');
      }
      expect(SentenceBook.key(5), 'sentences_5');
    });

    test('the first level follows the age', () {
      expect(sentenceLevelFor(AgeBand.atfal), SentenceLevel.easy);
      expect(sentenceLevelFor(AgeBand.nashia), SentenceLevel.medium);
      expect(sentenceLevelFor(AgeBand.murahiqun), SentenceLevel.hard);
      expect(sentenceLevelFor(null), SentenceLevel.easy);
    });
  });

  group('sentence screen', () {
    late _Audio audio;

    Future<_MemSettings> open(WidgetTester t,
        {required int age,
        Size size = const Size(1080, 2340),
        SentenceBank? bank,
        ThemeData? theme}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = _kid(age: age);
      final s = _MemSettings();
      audio = _Audio();
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
          lessonAudioProvider.overrideWithValue(audio),
          sentenceBankProvider.overrideWith((_) async => bank ?? _bank),
        ],
        child: MaterialApp(
          theme: theme,
          home: const Directionality(
              textDirection: TextDirection.rtl,
              child: SentenceGameScreen(seed: 1)),
        ),
      ));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      return s;
    }

    /// خط الاختبار أعرض من الخط العربي، فقد تنزل البطاقات تحت الشاشة.
    Future<void> tapTile(WidgetTester t, int i) async {
      final f = find.byKey(Key('sentence_tile_$i'));
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await t.pump(const Duration(milliseconds: 50));
    }

    /// البطاقات مرتبة في الاختبار (بلا خلط): كلمات الجملة الأولى أولًا.
    Future<void> build(WidgetTester t, int words) async {
      for (var i = 0; i < words; i++) {
        await tapTile(t, i);
      }
    }

    int slots() => find
        .byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('sentence_slot_'))
        .evaluate()
        .length;

    Tactile tile(WidgetTester t, int i) => t.widget<Tactile>(find.ancestor(
        of: find.byKey(Key('sentence_tile_$i')),
        matching: find.byType(Tactile)));

    testWidgets('a 7-year-old builds five sentences and hears each one',
        (t) async {
      final s = await open(t, age: 7);
      expect(find.text('رتّب الجملة'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        expect(slots(), 3, reason: 'easy sentences are three words');
        await build(t, 3);
        expect(find.byKey(const Key('sentence_solved')), findsOneWidget);
        // تُسمع الجملة حين تكتمل، بلا «ويصحّ أيضًا» لأنها بالترتيب الأول.
        expect(audio.played, hasLength(i + 1));
        expect(audio.played.last, startsWith('assets/audio/sentences/e_'));
        expect(find.byKey(const Key('sentence_also')), findsNothing);
        expect(find.byKey(const Key('sentence_tip')), findsNothing);
        if (i < 4) {
          await t.tap(find.byKey(const Key('sentence_next')));
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('sentence_done')), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsOneWidget);
      expect(
          SentenceBook.decode(s.data[SentenceBook.key(5)])
              .starsOf(SentenceLevel.easy),
          3);

      await fitsNarrowPhone(t, 'sentence_done');
      // مستوى أصعب: جمل أطول ومعها كلمة زائدة، وبلا سماعة قبل الحل.
      await t.tap(find.byKey(const Key('sentence_harder')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('sentence_done')), findsNothing);
      final n = slots();
      expect(n, inInclusiveRange(4, 5));
      expect(find.byKey(Key('sentence_tile_$n')), findsOneWidget);
      expect(find.byKey(const Key('sentence_listen')), findsNothing);
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('every mark of a word stays on its card, loose and placed',
        (t) async {
      await loadAppFont();
      final easy = _bank.of(SentenceLevel.easy);
      for (var i = 0; i < easy.length; i += 5) {
        await t.pumpWidget(const SizedBox());
        await open(t,
            age: 7,
            size: const Size(1080, 2220),
            theme: AppTheme.light(),
            bank: SentenceBank(
                easy.sublist(min(i, easy.length - 5)).take(5).toList()));
        for (var n = 0; n < 5; n++) {
          expect(await outsideCards(t), isEmpty, reason: '$i.$n');
          for (var w = 0; w < 3; w++) {
            await tapTile(t, w);
            expect(await outsideCards(t), isEmpty, reason: '$i.$n ← $w');
            if (w == 2) break;
            // والمكان الممتلئ بارتفاع الفارغ، فلا يتحرك ما تحته.
            expect({
              for (var j = 0; j < 3; j++)
                t.getSize(find.byKey(Key('sentence_slot_$j'))).height
            }, hasLength(1));
          }
          if (n < 4) {
            await t.tap(find.byKey(const Key('sentence_next')));
            await t.pump(const Duration(milliseconds: 500));
          }
        }
        await t.pump(const Duration(seconds: 1));
      }
    });

    testWidgets('a wrong word shakes, then the right one glows', (t) async {
      final semantics = t.ensureSemantics();
      await open(t, age: 7);
      expect(find.bySemanticsLabel('رتّبت 0 من 5'), findsOneWidget);
      // السهل يُسمع قبل الحل.
      await t.tap(find.byKey(const Key('sentence_listen')));
      await t.pump(const Duration(milliseconds: 100));
      expect(audio.played, hasLength(1));
      // البطاقة الثالثة آخر الجملة: لا تبدؤها.
      await tapTile(t, 2);
      await t.pump(const Duration(milliseconds: 100));
      expect(tile(t, 0).color, Colors.white);
      await tapTile(t, 2);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('sentence_tile_2')), findsOneWidget);
      // بعد خطأين تلمع الكلمة الأولى.
      expect(tile(t, 0).color, const Color(0xFFFFF1C2));
      await t.pump(const Duration(milliseconds: 1300));
      await build(t, 3);
      expect(find.bySemanticsLabel('رتّبت 1 من 5'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500));
      semantics.dispose();
    });

    testWidgets('the words light up as the sentence is read', (t) async {
      await open(t, age: 7);
      await build(t, 3);
      ReadAlongText text() => t.widget<ReadAlongText>(find.descendant(
          of: find.byKey(const Key('sentence_solved')),
          matching: find.byType(ReadAlongText)));
      expect(text().word, -1);
      final title = text().text;
      final s = _bank.sentences.firstWhere((s) => s.text == title);
      audio.at(s.audioMarks![1] + 10);
      await t.pump();
      expect(text().word, 1);
      audio.at(s.audioMarks![2] + 10);
      await t.pump();
      expect(text().word, 2);
      // انتهى المقطع: لا كلمة ملوّنة.
      audio.finish();
      await t.pump();
      expect(text().word, -1);
      // وزر السماعة يعيده.
      await t.tap(find.byKey(const Key('sentence_speak')));
      await t.pump();
      expect(audio.played, hasLength(2));
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('a teen builds the other order and learns the rule', (t) async {
      await open(t, age: 13);
      final sentences = <String>{};
      // نبحث في الدور عن جملة لها ترتيب آخر، ونرتّبها به.
      for (var i = 0; i < 5; i++) {
        final solved = find.byKey(const Key('sentence_solved'));
        expect(solved, findsNothing);
        final n = slots();
        expect(n, inInclusiveRange(4, 6));
        // البطاقات بلا تشكيل في الصعب.
        final cards = [
          for (var j = 0; j < 8; j++)
            if (find.byKey(Key('sentence_tile_$j')).evaluate().isNotEmpty)
              t
                  .widget<Text>(find.descendant(
                      of: find.byKey(Key('sentence_tile_$j')),
                      matching: find.byType(Text)))
                  .data!,
        ];
        for (final c in cards) {
          expect(_harakah.hasMatch(c), isFalse, reason: c);
        }
        final s = _bank.of(SentenceLevel.hard).firstWhere((s) =>
            s.words.length == n &&
            withoutHarakat(s.tileWords.join(' ')) == cards.join(' '));
        sentences.add(s.id);
        final order = s.alts.isEmpty ? s.words : s.orders[1];
        for (final w in order) {
          await tapTile(t, s.tileWords.indexOf(w));
        }
        expect(solved, findsOneWidget);
        expect(find.byKey(const Key('sentence_tip')), findsOneWidget);
        expect(find.text(s.tip!), findsOneWidget);
        if (s.alts.isNotEmpty) {
          // جملته تبقى، وتحتها الترتيب الأول بصوته.
          expect(find.byKey(const Key('sentence_also')), findsOneWidget);
          expect(slots(), n);
        } else {
          expect(find.byKey(const Key('sentence_also')), findsNothing);
          expect(slots(), 0);
        }
        expect(audio.played.last, s.audio);
        if (i < 4) {
          await t.tap(find.byKey(const Key('sentence_next')));
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      expect(sentences, hasLength(5));
      expect(find.byKey(const Key('sentence_harder')), findsNothing);
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('on a small phone the answer and its rule scroll into view',
        (t) async {
      // 360×640: الجملة الصعبة بترتيبها الآخر وقاعدتها أطول من الشاشة.
      await open(t, age: 13, size: const Size(1080, 1920));
      final n = slots();
      final cards = [
        for (var j = 0; j < 8; j++)
          if (find.byKey(Key('sentence_tile_$j')).evaluate().isNotEmpty)
            t
                .widget<Text>(find.descendant(
                    of: find.byKey(Key('sentence_tile_$j')),
                    matching: find.byType(Text)))
                .data!,
      ];
      final s = _bank.of(SentenceLevel.hard).firstWhere((s) =>
          s.words.length == n &&
          withoutHarakat(s.tileWords.join(' ')) == cards.join(' '));
      final order = s.alts.isEmpty ? s.words : s.orders[1];
      for (final w in order) {
        await tapTile(t, s.tileWords.indexOf(w));
      }
      final scroll = t.state<ScrollableState>(find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable)));
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      // نزلت الصفحة: القاعدة كاملة فوق زر «الجملة التالية».
      expect(scroll.position.pixels, scroll.position.maxScrollExtent);
      final tip = t.getRect(find.byKey(const Key('sentence_tip')));
      final next = t.getRect(find.byKey(const Key('sentence_next')));
      expect(tip.bottom, lessThanOrEqualTo(next.top));
      expect(tip.top, greaterThan(0));
      // والجملة التالية تبدأ من أعلى الصفحة.
      await t.tap(find.byKey(const Key('sentence_next')));
      await t.pump(const Duration(milliseconds: 100));
      expect(scroll.position.pixels, 0);
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('the arabic section opens the game for every reader',
        (t) async {
      for (final age in [3, 7, 10, 13]) {
        final band = bandForAge(age);
        final router = GoRouter(routes: [
          GoRoute(
              path: '/',
              builder: (_, __) =>
                  const SectionScreen(sectionId: SectionIds.arabic)),
          GoRoute(
              path: '/sentences',
              builder: (_, __) => const Scaffold(body: Text('sentences page'))),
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
        final tileFinder = find.byKey(const Key('open_sentences'));
        if (band == AgeBand.buraem) {
          expect(tileFinder, findsNothing, reason: 'age $age');
          continue;
        }
        expect(tileFinder, findsOneWidget, reason: 'age $age');
        if (band == AgeBand.murahiqun) {
          // المراهقون: لا «قاعدة» ولا ألعاب حروف، فالمدخل بطاقة بجانب
          // «الكلمات المخفية».
          expect(find.text('رتّب\nالجملة'), findsOneWidget);
          expect(find.byKey(const Key('open_trace')), findsNothing);
          expect(t.getRect(find.byKey(const Key('open_wordsearch'))).top,
              t.getRect(tileFinder).top);
        } else {
          // الأطفال والناشئة: بطاقة صغيرة بجانب «أكتب الحروف» و«بالونات الحروف»،
          // والدرس الأول ظاهر في الشاشة تحتها.
          expect(find.text('رتّب\nالجملة'), findsOneWidget);
          final row = t.getRect(find.byKey(const Key('open_sentences')));
          for (final k in ['open_trace', 'open_balloons_arabic']) {
            expect(t.getRect(find.byKey(Key(k))).top, row.top, reason: k);
          }
          expect(t.getRect(find.text('درس')).bottom,
              lessThan(t.view.physicalSize.height / t.view.devicePixelRatio));
        }
        await t.tap(tileFinder);
        await t.pumpAndSettle();
        expect(find.text('sentences page'), findsOneWidget);
      }
    });
  });
}
