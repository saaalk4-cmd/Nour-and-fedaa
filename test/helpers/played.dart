/// ما يُقال في اللعبة حين يصيب الطفل وحين يخطئ، وما يراه في آخرها: يلعبها
/// الاختبار كما يلعبها هو، والأسئلة نفسها في كل تشغيل. تمشيها `seldom_seen.dart`.
library;

import 'dart:math';

import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/next_ayah_quiz.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:buraq/domain/sentence_builder.dart';
import 'package:buraq/features/play/balloon_screen.dart';
import 'package:buraq/features/play/sentence_screen.dart';
import 'package:buraq/features/play/word_screen.dart';
import 'package:buraq/features/play/word_search_screen.dart';
import 'package:buraq/features/qaida/qaida_screens.dart';
import 'package:buraq/features/review/review_today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'whole_app.dart';

/// يفتح [screen] فوق ما على الشاشة كما يفتحها الطفل، ثم يغلقها بعد [play].
Future<void> _playing(
    WidgetTester t, Widget screen, Future<void> Function() play) async {
  final app0 = app.read(routerProvider).routerDelegate.navigatorKey;
  app0.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await settle(t);
  await play();
  app0.currentState!.pop();
  await settle(t);
}

/// يلمس [name]، ولو كان تحت آخر الشاشة.
Future<void> _tap(WidgetTester t, String name) async {
  await t.ensureVisible(key(name));
  await t.pump();
  await t.tap(key(name));
  await settle(t);
}

bool _there(String name) => key(name).evaluate().isNotEmpty;

/// كم مفتاحًا اسمه [name] بعده رقم: `word_slot_0` ثم `word_slot_1`…
int _count(String name) {
  var n = 0;
  while (_there('$name$n')) {
    n++;
  }
  return n;
}

/// «ركّب اسم الصورة»: يلمس الحروف بترتيبها (لا تُخلط في الاختبارات).
Future<void> wordsPlayed(WidgetTester t, Look look) =>
    _playing(t, const WordGameScreen(seed: 3), () async {
      for (var word = 1;; word++) {
        for (var i = 0, n = _count('word_slot_'); i < n; i++) {
          await _tap(t, 'word_tile_$i');
        }
        if (_there('word_done')) break;
        if (word == 1) await look('ركّب اسم الصورة: كلمة اكتملت');
        await _tap(t, 'word_next');
      }
      await look('ركّب اسم الصورة: آخر الدور');
    });

/// «رتّب الجملة»: يخطئ مرتين فتلمع الكلمة الصحيحة، ثم يرتّبها كلها.
Future<void> sentencesPlayed(WidgetTester t, Look look) =>
    _playing(t, const SentenceGameScreen(seed: 3), () async {
      for (var i = 0; i < 2; i++) {
        await _tap(t, 'sentence_tile_1');
      }
      await look('رتّب الجملة: كلمة تلمع');
      for (var sentence = 1;; sentence++) {
        for (var i = 0, n = _count('sentence_slot_'); i < n; i++) {
          await _tap(t, 'sentence_tile_$i');
        }
        if (_there('sentence_done')) break;
        await look('رتّب الجملة: الجملة $sentence اكتملت');
        await _tap(t, 'sentence_next');
      }
      await look('رتّب الجملة: آخر الدور');
    });

/// «رتّب الجملة» وقد رتّبها الطفل ترتيبًا صحيحًا آخر: يرى الترتيب الأول تحت ترتيبه.
Future<void> sentenceOtherwise(WidgetTester t, Look look) async {
  final bank = (await t.runAsync(() => app.read(sentenceBankProvider.future)))!;
  SentenceRound dealt(int seed) =>
      SentenceRound.start(bank, sentenceLevelFor(AgeBand.nashia),
          random: Random(seed), shuffle: false);
  var seed = 0;
  while (dealt(seed).current.alts.isEmpty) {
    seed++;
  }
  final round = dealt(seed);
  await _playing(t, SentenceGameScreen(seed: seed), () async {
    for (final word in round.current.orders[1]) {
      final tile = round.tiles.firstWhere((x) => !x.used && x.word == word).id;
      round.tap(tile);
      await _tap(t, 'sentence_tile_$tile');
    }
    expect(key('sentence_also'), findsOneWidget);
    await look('رتّب الجملة: ترتيب آخر صحيح');
  });
}

/// «لعبة الذاكرة»: بطاقتان لا تتشابهان، ثم الأزواج كلها (نصفها الثاني كالأول هنا).
Future<void> memoryPlayed(WidgetTester t, Look look) async {
  await goTo(t, '/memory');
  await _tap(t, 'memory_card_0');
  await _tap(t, 'memory_card_1');
  await t.pump(const Duration(seconds: 1));
  final pairs = _count('memory_card_') ~/ 2;
  for (var i = 0; i < pairs; i++) {
    await _tap(t, 'memory_card_$i');
    await _tap(t, 'memory_card_${i + pairs}');
    if (i == 0) await look('لعبة الذاكرة: أول زوج');
  }
  expect(key('memory_done'), findsOneWidget);
  await look('لعبة الذاكرة: آخر الدور');
}

/// «الكلمات المخفية»: يطلب تلميحًا، ثم يجد الكلمات كلها في الشبكة.
Future<void> hiddenWordsPlayed(WidgetTester t, Look look) =>
    _playing(t, const WordSearchScreen(seed: 3), () async {
      await _tap(t, 'ws_hint');
      final size = _count('ws_cell_0_');
      final letters = [
        for (var r = 0; r < size; r++)
          [
            for (var c = 0; c < size; c++)
              t.widget<Semantics>(key('ws_cell_${r}_$c')).properties.label!,
          ],
      ];
      String at(int r, int c) =>
          r < 0 || c < 0 || r >= size || c >= size ? '' : letters[r][c];

      /// أول [word] وآخرها في الشبكة، في أي اتجاه من الثمانية.
      List<String> ends(String word) {
        final last = word.length - 1;
        for (var r = 0; r < size; r++) {
          for (var c = 0; c < size; c++) {
            for (var way = 0; way < 9; way++) {
              final (dr, dc) = (way ~/ 3 - 1, way % 3 - 1);
              final read = [
                for (var i = 0; i <= last; i++) at(r + dr * i, c + dc * i)
              ];
              if (read.join() == word) {
                return [
                  'ws_cell_${r}_$c',
                  'ws_cell_${r + dr * last}_${c + dc * last}',
                ];
              }
            }
          }
        }
        throw StateError('$word ليست في الشبكة');
      }

      for (var i = 0, n = _count('ws_word_'); i < n; i++) {
        final word = t
            .widget<Text>(find.descendant(
                of: key('ws_word_$i'), matching: find.byType(Text)))
            .data!;
        for (final cell in ends(word)) {
          await _tap(t, cell);
        }
        if (i == 0) await look('الكلمات المخفية: أول كلمة، وتلميح');
      }
      expect(key('ws_done'), findsOneWidget);
      await look('الكلمات المخفية: آخر الدور');
    });

/// «بالونات الحروف»: يفرقع المطلوب كلما ظهر بعيدًا عن غيره، حتى آخر الدور.
Future<void> balloonsPlayed(WidgetTester t, Look look) =>
    _playing(t, const BalloonGameScreen(seed: 3), () async {
      /// مراكز بالونات [kind] الظاهرة كلها: t مطلوب، وx غيره.
      Iterable<Offset> inSight(String kind) {
        final sky = t.getRect(key('balloon_field')).deflate(12);
        return find
            .byWidgetPredicate((w) => switch (w.key) {
                  ValueKey(:final String value) =>
                    value.startsWith('balloon_${kind}_'),
                  _ => false,
                })
            .evaluate()
            .map((e) => e.renderObject! as RenderBox)
            .map((b) => b.localToGlobal(b.size.center(Offset.zero)))
            .where(sky.contains);
      }

      for (var i = 0; !_there('balloon_done') && i < 900; i++) {
        final others = inSight('x').toList();
        final clear = inSight('t')
            .where((c) => others.every((o) => (o - c).distance > 100))
            .firstOrNull;
        if (clear != null) await t.tapAt(clear);
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(key('balloon_done'), findsOneWidget);
      await settle(t);
      await look('بالونات الحروف: آخر الدور');
    });

/// «القاعدة»: مرحلة أتقنها، وآخر المراحل، ومرحلة تعثّر فيها.
Future<void> qaidaPlayed(WidgetTester t, Look look) async {
  for (final (stage, right) in [
    (QaidaStage.values.first, true),
    (QaidaStage.values.last, true),
    (QaidaStage.values.first, false),
  ]) {
    await _playing(t, QaidaRoundScreen(stage: stage, seed: 3), () async {
      final said = right ? 'صواب' : 'خطأ';
      for (final (i, q) in buildQaidaRound(stage, seed: 3).indexed) {
        await _tap(t,
            'qaida_option_${right ? q.answer : (q.answer + 1) % q.options.length}');
        if (i == 0) await look('القاعدة: ${stage.name}، $said');
        await _tap(t, 'qaida_next');
      }
      expect(key('qaida_verdict'), findsOneWidget);
      await look('القاعدة: نتيجة ${stage.name}، $said');
    });
  }
}

/// «أكمل الآية»: يعرف الآية التالية، ثم ينساها، من «سماء حفظي» ومن المراجعة.
Future<void> nextAyahPlayed(WidgetTester t, Look look) async {
  await goTo(t, '/recite/112');
  final questions = buildNextAyahQuiz([
    for (final a in app.read(surahProvider(112)).value!.ayahs) a.text,
  ], seed: 3);
  for (final due in [true, false]) {
    for (final knows in [true, false]) {
      final said = '${knows ? 'صواب' : 'خطأ'}${due ? '، مراجعة' : ''}';
      await _playing(t, NextAyahQuizScreen(surah: 112, due: due, seed: 3),
          () async {
        for (final (i, q) in questions.indexed) {
          final pick = knows ? q.answer : (q.answer + 1) % q.options.length;
          await t.scrollUntilVisible(key('quiz_option_$pick'), 80,
              scrollable: find
                  .descendant(
                      of: find.byType(NextAyahQuizScreen),
                      matching: find.byType(Scrollable))
                  .first);
          await _tap(t, 'quiz_option_$pick');
          if (i == 0 && due) await look('أكمل الآية: $said');
          await _tap(t, 'quiz_next');
        }
        expect(key('quiz_verdict'), findsOneWidget);
        await look('أكمل الآية: نتيجة $said');
      });
    }
  }
}
