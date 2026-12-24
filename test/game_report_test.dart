import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/balloon_game.dart';
import 'package:buraq/domain/game_report.dart';
import 'package:buraq/domain/letter_trace.dart';
import 'package:buraq/domain/memory_game.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:buraq/domain/sentence_builder.dart';
import 'package:buraq/domain/word_builder.dart';
import 'package:buraq/domain/word_search.dart';
import 'package:flutter_test/flutter_test.dart';

GameStat _of(List<GameStat> games, String id) =>
    games.firstWhere((g) => g.id == id);

void main() {
  test('each age sees the Arabic games it can play', () {
    List<String> ids(AgeBand b) => [for (final g in arabicGameStats(b)) g.id];
    // البراعم: ألعاب ركن اللعب بلا قراءة.
    expect(ids(AgeBand.buraem), ['trace', 'balloons']);
    // القاعدة للأطفال والناشئة، والكلمات والجمل لكل من يقرأ، والكلمات المخفية
    // للناشئة والمراهقين.
    expect(ids(AgeBand.atfal),
        ['qaida', 'trace', 'balloons', 'words', 'sentences']);
    expect(ids(AgeBand.nashia),
        ['qaida', 'trace', 'balloons', 'words', 'sentences', 'wordsearch']);
    expect(ids(AgeBand.murahiqun),
        ['trace', 'balloons', 'words', 'sentences', 'wordsearch']);
    for (final g in arabicGameStats(AgeBand.atfal)) {
      expect(g.played, isFalse, reason: g.id);
    }
  });

  test('progress comes from the saved game books', () {
    final games = arabicGameStats(
      AgeBand.atfal,
      trace: const TraceBook({'ب': 3, 'ت': 1}).encode(),
      balloons: const BalloonBook({BalloonLevel.easy: 2}).encode(),
      words: const WordBook({WordLevel.easy: 3, WordLevel.hard: 1}).encode(),
      sentences: const SentenceBook({SentenceLevel.medium: 2}).encode(),
      qaida:
          const QaidaProgress({QaidaStage.forms: 0.9, QaidaStage.harakat: 0.4})
              .encode(),
    );
    final trace = _of(games, 'trace');
    expect(trace.played, isTrue);
    expect(trace.progress, 'الحروف المكتوبة: 2 من 28');
    expect((trace.done, trace.total), (2, 28));
    expect(_of(games, 'balloons').levels, [2, 0, 0]);
    expect(_of(games, 'words').levels, [3, 0, 1]);
    expect(_of(games, 'sentences').levels, [0, 2, 0]);
    final qaida = _of(games, 'qaida');
    expect(qaida.played, isTrue);
    expect(qaida.progress, 'المراحل المتقنة: 1 من 3، والآن: الحركات');
    expect((qaida.done, qaida.total), (1, 3));
    expect(
        _of(
                arabicGameStats(AgeBand.atfal,
                    qaida: QaidaProgress({
                      for (final s in QaidaStage.values) s: 1.0,
                    }).encode()),
                'qaida')
            .progress,
        'اكتملت المراحل الثلاث');
    // سجل تالف يُقرأ «لم يلعبها».
    expect(_of(arabicGameStats(AgeBand.nashia, words: '{'), 'words').played,
        isFalse);
    final search = _of(
        arabicGameStats(AgeBand.murahiqun,
            wordSearch: const WordSearchBook({SearchLevel.medium: 3}).encode()),
        'wordsearch');
    expect(search.played, isTrue);
    expect(search.levels, [0, 3, 0]);
    expect(search.where, 'قسم «عربيتي»');
  });

  test('the child sees only the games they played, memory game last', () {
    expect(playedGames(), isEmpty);
    final games = playedGames(
      trace: const TraceBook({'ب': 3}).encode(),
      wordSearch: const WordSearchBook({SearchLevel.easy: 3}).encode(),
      memory:
          const MemoryBook({MemoryLevel.easy: 2, MemoryLevel.hard: 1}).encode(),
      // لم يلعب الجمل: سجل فارغ أو تالف لا يظهر.
      sentences: '{',
    );
    expect([for (final g in games) g.id], ['trace', 'wordsearch', 'memory']);
    expect(_of(games, 'memory').levels, [2, 0, 1]);
    expect(_of(games, 'wordsearch').levels, [3, 0, 0]);
    // ما لعبه في فئة سابقة يبقى له: القاعدة بعد الثانية عشرة.
    expect(
        playedGames(
                qaida: const QaidaProgress({QaidaStage.forms: 0.9}).encode())
            .map((g) => g.id),
        ['qaida']);
    // وبلا فئة تظهر كل ألعاب العربية.
    expect([for (final g in arabicGameStats(null)) g.id],
        ['qaida', 'trace', 'balloons', 'words', 'sentences', 'wordsearch']);
  });

  test('one tip: a first game by age, then the next level', () {
    expect(gamesTip(AgeBand.buraem, arabicGameStats(AgeBand.buraem)),
        contains('«بالونات الحروف»'));
    expect(gamesTip(AgeBand.atfal, arabicGameStats(AgeBand.atfal)),
        contains('«ركّب اسم الصورة»'));
    expect(gamesTip(AgeBand.murahiqun, arabicGameStats(AgeBand.murahiqun)),
        'لم تُجرَّب ألعاب العربية بعد. «رتّب الجملة» في قسم «عربيتي» بداية لطيفة.');

    // ثلاث نجوم في السهل ولم يجرّب المتوسط: نقترحه.
    final easyDone = arabicGameStats(AgeBand.atfal,
        sentences: const SentenceBook({SentenceLevel.easy: 3}).encode());
    expect(gamesTip(AgeBand.atfal, easyDone),
        'ثلاث نجوم في المستوى السهل من «رتّب الجملة»! شجّع طفلك على تجربة المستوى المتوسط.');

    // نجمتان فقط، أو جرّب المستوى التالي: لا نصيحة.
    for (final book in [
      const SentenceBook({SentenceLevel.easy: 2}),
      const SentenceBook({SentenceLevel.easy: 3, SentenceLevel.medium: 1}),
      const SentenceBook({SentenceLevel.hard: 3}),
    ]) {
      expect(
          gamesTip(AgeBand.murahiqun,
              arabicGameStats(AgeBand.murahiqun, sentences: book.encode())),
          isNull,
          reason: book.encode());
    }
  });
}
