import 'age_band.dart';
import 'arabic_digits.dart';
import 'balloon_game.dart';
import 'letter_trace.dart';
import 'memory_game.dart';
import 'qaida.dart';
import 'sentence_builder.dart';
import 'word_builder.dart';
import 'word_search.dart';

/// تقدّم الطفل في لعبة من ألعاب العربية كما يراه ولي الأمر في التقرير.
/// يُقرأ من سجلات الألعاب المحفوظة على الجهاز، بلا بيانات جديدة.
class GameStat {
  const GameStat({
    required this.id,
    required this.emoji,
    required this.title,
    required this.where,
    required this.played,
    this.levels = const [],
    this.progress,
    this.done,
    this.total,
  });

  final String id;
  final String emoji;
  final String title;

  /// أين يجدها الطفل، لنصيحة ولي الأمر.
  final String where;

  /// لعبها مرة على الأقل.
  final bool played;

  /// أفضل نجوم كل مستوى بالترتيب (سهل، متوسط، صعب)، و0 لما لم يلعبه.
  /// فارغة للألعاب بلا مستويات.
  final List<int> levels;

  /// تقدّمه في الألعاب بلا مستويات («الحروف المكتوبة: 12 من 28»).
  final String? progress;

  /// التقدّم نفسه بالأرقام (12 من 28)، لشريط الطفل في «إنجازاتي».
  final int? done;
  final int? total;
}

/// أسماء المستويات في النصيحة («المستوى السهل»).
const _levelNames = ['السهل', 'المتوسط', 'الصعب'];

/// ألعاب العربية التي تظهر للطفل في فئته، وتقدّمه في كل منها، من سجلاتها
/// المحفوظة (نص كل سجل كما في الإعدادات، أو null). وبلا فئة: كل الألعاب.
List<GameStat> arabicGameStats(
  AgeBand? band, {
  String? trace,
  String? balloons,
  String? words,
  String? sentences,
  String? wordSearch,
  String? qaida,
}) {
  // «ركّب اسم الصورة» و«رتّب الجملة» لمن يقرأ، والقاعدة للأطفال والناشئة،
  // و«الكلمات المخفية» للناشئة والمراهقين، كما في ركن اللعب وقسم «عربيتي».
  bool shows(Set<AgeBand> bands) => band == null || bands.contains(band);
  final reader = shows({AgeBand.atfal, AgeBand.nashia, AgeBand.murahiqun});
  final older = shows({AgeBand.nashia, AgeBand.murahiqun});
  final t = TraceBook.decode(trace);
  final b = BalloonBook.decode(balloons);
  final w = WordBook.decode(words);
  final s = SentenceBook.decode(sentences);
  final ws = WordSearchBook.decode(wordSearch);
  final q = QaidaProgress.decode(qaida);
  final mastered = QaidaStage.values.where(q.mastered).length;
  final now = QaidaStage.values.where((x) => !q.mastered(x)).firstOrNull;
  return [
    if (shows({AgeBand.atfal, AgeBand.nashia}))
      GameStat(
        id: 'qaida',
        emoji: '📘',
        title: 'القاعدة: أقرأ خطوة بخطوة',
        where: 'قسم «عربيتي»',
        played: q.best.values.any((v) => v > 0),
        done: mastered,
        total: QaidaStage.values.length,
        progress: now == null
            ? 'اكتملت المراحل الثلاث'
            : 'المراحل المتقنة: ${displayDigits(mastered)} من ${displayDigits(QaidaStage.values.length)}، والآن: ${now.title}',
      ),
    GameStat(
      id: 'trace',
      emoji: '✏️',
      title: 'اكتب الحروف',
      where: 'ركن اللعب',
      played: t.done > 0,
      done: t.done,
      total: arabicLetters.length,
      progress:
          'الحروف المكتوبة: ${displayDigits(t.done)} من ${displayDigits(arabicLetters.length)}',
    ),
    GameStat(
      id: 'balloons',
      emoji: '🎈',
      title: 'بالونات الحروف',
      where: 'ركن اللعب',
      played: b.best.isNotEmpty,
      levels: [for (final l in BalloonLevel.values) b.starsOf(l)],
    ),
    if (reader)
      GameStat(
        id: 'words',
        emoji: '🦆',
        title: 'ركّب اسم الصورة',
        where: 'ركن اللعب (بطاقة «كلمات»)',
        played: w.best.isNotEmpty,
        levels: [for (final l in WordLevel.values) w.starsOf(l)],
      ),
    if (reader)
      GameStat(
        id: 'sentences',
        emoji: '🧩',
        title: 'رتّب الجملة',
        where: 'قسم «عربيتي»',
        played: s.best.isNotEmpty,
        levels: [for (final l in SentenceLevel.values) s.starsOf(l)],
      ),
    if (older)
      GameStat(
        id: 'wordsearch',
        emoji: '🔎',
        title: 'الكلمات المخفية',
        where: 'قسم «عربيتي»',
        played: ws.best.isNotEmpty,
        levels: [for (final l in SearchLevel.values) ws.starsOf(l)],
      ),
  ];
}

/// ما لعبه الطفل كما يراه هو في «إنجازاتي»: ألعاب العربية ثم لعبة الذاكرة،
/// ما لعبه منها فقط، بأفضل نجومه في كل مستوى. بلا مقارنة. وبلا تقييد بفئته
/// الآن: قاعدة أتقنها قبل الثانية عشرة تبقى من إنجازاته بعدها.
List<GameStat> playedGames({
  String? trace,
  String? balloons,
  String? words,
  String? sentences,
  String? wordSearch,
  String? qaida,
  String? memory,
}) {
  final m = MemoryBook.decode(memory);
  return [
    for (final g in arabicGameStats(null,
        trace: trace,
        balloons: balloons,
        words: words,
        sentences: sentences,
        wordSearch: wordSearch,
        qaida: qaida))
      if (g.played) g,
    if (m.best.isNotEmpty)
      GameStat(
        id: 'memory',
        // صورها من رسوم الحديقة، وعبّاد الشمس واحدة منها.
        emoji: '🌻',
        title: 'لعبة الذاكرة',
        where: 'ركن اللعب',
        played: true,
        levels: [for (final l in MemoryLevel.values) m.starsOf(l)],
      ),
  ];
}

/// نصيحة واحدة لولي الأمر: لعبة يبدأ بها إن لم يلعب شيئًا، أو مستوى أعلى
/// بعد أن أتقن ما قبله بثلاث نجوم. null إن لم يكن عندنا ما نقترحه.
String? gamesTip(AgeBand band, List<GameStat> games) {
  if (games.isEmpty) return null;
  if (!games.any((g) => g.played)) {
    // بداية تناسب العمر: يسمع الحرف ويفرقعه، أو يركّب اسم صورة، أو يرتّب جملة.
    final first = switch (band) {
      AgeBand.buraem => 'balloons',
      AgeBand.atfal => 'words',
      AgeBand.nashia || AgeBand.murahiqun => 'sentences',
    };
    final g = games.where((g) => g.id == first).firstOrNull ?? games.first;
    return 'لم تُجرَّب ألعاب العربية بعد. «${g.title}» في ${g.where} بداية لطيفة.';
  }
  for (final g in games) {
    for (var i = 0; i + 1 < g.levels.length; i++) {
      if (g.levels[i] == 3 && g.levels[i + 1] == 0) {
        return 'ثلاث نجوم في المستوى ${_levelNames[i]} من «${g.title}»! '
            'شجّع طفلك على تجربة المستوى ${_levelNames[i + 1]}.';
      }
    }
  }
  return null;
}
