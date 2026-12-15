import 'dart:convert';
import 'dart:math';

import 'read_along.dart';

/// «رتّب الجملة»: كلمات جملة مخلوطة، والطفل يلمسها بالترتيب حتى تصير جملة
/// صحيحة. الجمل في [sentenceBankAsset]: جمل يومية بلا نص ديني، مشكولة كاملة،
/// ولكل جملة صوت يُسمع حين تكتمل وتتلوّن كلمته مع الصوت.
///
/// العربية تقبل أكثر من ترتيب (الفعل قبل الفاعل أو بعده)، فلكل جملة ترتيباتها
/// الصحيحة ([ArabicSentence.alts])، وقد يختلف فيها الفعل («يلعبُ الأولادُ» و«الأولادُ
/// يلعبونَ»). وفي المتوسط والصعب كلمة زائدة تخالف الجملة في التذكير والتأنيث
/// أو في الإعراب الظاهر، فلا تصلح في أي مكان منها.
const sentenceBankAsset = 'assets/content/sentences.json';

enum SentenceLevel {
  /// ثلاث كلمات مشكولة، بلا كلمة زائدة.
  easy,

  /// أربع كلمات أو خمس، ومعها كلمة تخالف التذكير والتأنيث.
  medium,

  /// خمس كلمات أو ست، والكلمة الزائدة تخالف الإعراب (الجمع والمثنى
  /// والأسماء الخمسة والأفعال الخمسة).
  hard;

  /// بطاقات السهل مشكولة لمن يتعلم القراءة، والباقي بلا تشكيل.
  bool get voweled => this == easy;
}

final _harakat = RegExp('[ً-ْ]');

/// الكلمة بلا تشكيل.
String withoutHarakat(String s) => s.replaceAll(_harakat, '');

class ArabicSentence {
  ArabicSentence({
    required this.id,
    required this.level,
    required this.emoji,
    required this.text,
    this.alts = const [],
    this.extras = const [],
    this.tip,
    this.audio,
    this.audioMarks,
  }) {
    final n = words.length;
    if (orders.any((o) => o.length != n)) {
      throw FormatException('ترتيبات «$id» ليست بعدد كلمات واحد');
    }
    if (extras.any((e) => orders.any((o) => o.contains(e)))) {
      throw FormatException('كلمة زائدة في «$id» تصلح في الجملة');
    }
  }

  factory ArabicSentence.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    final level =
        SentenceLevel.values.where((l) => l.name == j['level']).firstOrNull;
    if (level == null) throw FormatException('مستوى غير معروف في «$id»');
    final text = (j['text'] as String).trim();
    final audio = j['audio'] as String?;
    return ArabicSentence(
      id: id,
      level: level,
      emoji: j['emoji'] as String,
      text: text,
      alts: [for (final a in (j['alts'] as List?) ?? const []) a as String],
      extras: [for (final e in (j['extras'] as List?) ?? const []) e as String],
      tip: j['tip'] as String?,
      audio: audio,
      audioMarks: parseMarks(j['audio_marks'],
          audio: audio, counts: {readAlongWords(text).length}),
    );
  }

  final String id;
  final SentenceLevel level;
  final String emoji;

  /// الجملة مشكولة بترتيبها الأول، وهي التي يُسمع صوتها.
  final String text;

  /// ترتيبات أخرى صحيحة، مشكولة.
  final List<String> alts;

  /// كلمات زائدة لا تصلح في أي مكان من الجملة.
  final List<String> extras;

  /// قاعدة قصيرة تُعرض بعد الحل (المتوسط والصعب).
  final String? tip;

  final String? audio;

  /// بداية كل كلمة من [text] في [audio] بالمللي ثانية.
  final List<int>? audioMarks;

  List<String> get words => readAlongWords(text);

  /// كل ترتيب صحيح كلماتٍ مشكولة؛ الأول هو [text].
  List<List<String>> get orders =>
      [words, for (final a in alts) readAlongWords(a)];

  /// بطاقات الكلمات: كل كلمة بأكبر عدد تتكرر به في ترتيب واحد، بترتيب
  /// الجملة الأولى، ثم كلمات الترتيبات الأخرى، ثم الزائدة.
  List<String> get tileWords {
    final count = <String, int>{};
    for (final o in orders) {
      final here = <String, int>{};
      for (final w in o) {
        here[w] = (here[w] ?? 0) + 1;
      }
      for (final e in here.entries) {
        count[e.key] = max(count[e.key] ?? 0, e.value);
      }
    }
    return [
      for (final e in count.entries)
        for (var i = 0; i < e.value; i++) e.key,
      ...extras,
    ];
  }
}

/// جمل اللعبة كلها.
class SentenceBank {
  SentenceBank(List<ArabicSentence> sentences)
      : sentences = List.unmodifiable(sentences);

  factory SentenceBank.parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return SentenceBank([
      for (final s in j['sentences'] as List)
        ArabicSentence.fromJson(s as Map<String, dynamic>),
    ]);
  }

  final List<ArabicSentence> sentences;

  List<ArabicSentence> of(SentenceLevel l) => [
        for (final s in sentences)
          if (s.level == l) s,
      ];
}

class SentenceTile {
  SentenceTile(this.id, this.word);

  final int id;

  /// الكلمة مشكولة كما في الجملة.
  final String word;

  /// وُضعت في مكانها من الجملة.
  bool used = false;
}

enum SentenceTap { ignored, right, wrong, sentence }

/// دور من خمس جمل.
class SentenceRound {
  SentenceRound({
    required this.level,
    required List<ArabicSentence> sentences,
    Random? random,
    this.shuffle = true,
  })  : sentences = List.unmodifiable(sentences),
        _rnd = random ?? Random() {
    _deal();
  }

  /// جمل جديدة للمستوى، غير جمل الدور السابق [avoid] قدر الإمكان.
  factory SentenceRound.start(SentenceBank bank, SentenceLevel level,
      {Set<String> avoid = const {}, Random? random, bool shuffle = true}) {
    final rnd = random ?? Random();
    final pool = bank.of(level);
    final fresh = [
      for (final s in pool)
        if (!avoid.contains(s.id)) s,
    ];
    final from = fresh.length >= perRound ? fresh : pool;
    final picked = [...from]..shuffle(rnd);
    return SentenceRound(
        level: level,
        sentences: picked.take(perRound).toList(),
        random: rnd,
        shuffle: shuffle);
  }

  static const perRound = 5;

  final SentenceLevel level;
  final List<ArabicSentence> sentences;
  final bool shuffle;
  final Random _rnd;

  int index = 0;
  int misses = 0;
  List<SentenceTile> tiles = const [];

  /// البطاقات الموضوعة بالترتيب.
  final List<SentenceTile> placed = [];

  /// البطاقات التي لُمست خطأً في هذه الجملة (الخطأ يُحسب مرة لكل بطاقة).
  final _wrong = <int>{};

  /// اللمسات الخطأ في المكان الحالي؛ بعد اثنتين تُدلّ الطفل الكلمةُ الصحيحة.
  int _wrongHere = 0;

  ArabicSentence get current => sentences[index];
  int get length => current.words.length;
  int get filled => placed.length;
  List<String> get built => [for (final t in placed) t.word];
  bool get sentenceDone => filled == length;
  bool get done => index == sentences.length - 1 && sentenceDone;

  /// الجمل المكتملة.
  int get solved => index + (sentenceDone ? 1 : 0);

  int get stars => starsFor(misses);

  static int starsFor(int misses) => misses <= 1
      ? 3
      : misses <= 4
          ? 2
          : 1;

  /// الترتيب الذي اكتمل (0 = ترتيب [ArabicSentence.text])، أو null قبل الاكتمال.
  int? get matched {
    if (!sentenceDone) return null;
    final orders = current.orders;
    for (var i = 0; i < orders.length; i++) {
      if (_startsWith(orders[i], built)) return i;
    }
    return null;
  }

  /// الترتيبات الصحيحة التي تبدأ بما وُضع حتى الآن.
  Iterable<List<String>> get _open =>
      current.orders.where((o) => _startsWith(o, built));

  /// بعد لمستين خطأ في المكان نفسه: البطاقة التي تصلح الآن.
  int? get hint {
    if (sentenceDone || _wrongHere < 2) return null;
    for (final o in _open) {
      for (final t in tiles) {
        if (!t.used && t.word == o[filled]) return t.id;
      }
    }
    return null;
  }

  /// لمسة الطفل على البطاقة [id].
  SentenceTap tap(int id) {
    if (sentenceDone) return SentenceTap.ignored;
    final t = tiles.where((x) => x.id == id).firstOrNull;
    if (t == null || t.used) return SentenceTap.ignored;
    if (_open.any((o) => o[filled] == t.word)) {
      t.used = true;
      placed.add(t);
      _wrongHere = 0;
      return sentenceDone ? SentenceTap.sentence : SentenceTap.right;
    }
    if (_wrong.add(id)) misses++;
    _wrongHere++;
    return SentenceTap.wrong;
  }

  /// الجملة التالية بعد اكتمال هذه.
  void next() {
    if (!sentenceDone || done) return;
    index++;
    _deal();
  }

  void _deal() {
    placed.clear();
    _wrong.clear();
    _wrongHere = 0;
    final words = current.tileWords;
    tiles = [for (var i = 0; i < words.length; i++) SentenceTile(i, words[i])];
    if (!shuffle) return;
    // لا تبدأ البطاقات مرتبة جملةً صحيحة.
    for (var i = 0; i < 20; i++) {
      tiles.shuffle(_rnd);
      final shown = [for (final t in tiles) t.word];
      if (!current.orders.any((o) => _startsWith(shown, o))) break;
    }
  }

  static bool _startsWith(List<String> list, List<String> prefix) {
    if (prefix.length > list.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (list[i] != prefix[i]) return false;
    }
    return true;
  }
}

/// أفضل نجوم الطفل في كل مستوى. يُحفظ على الجهاز فقط ويُحذف مع الطفل.
class SentenceBook {
  const SentenceBook([this.best = const {}]);

  final Map<SentenceLevel, int> best;

  static String key(int childId) => 'sentences_$childId';

  int starsOf(SentenceLevel l) => best[l] ?? 0;

  SentenceBook record(SentenceLevel l, int stars) {
    if (stars < 1 || stars <= starsOf(l)) return this;
    return SentenceBook({...best, l: min(stars, 3)});
  }

  String encode() => jsonEncode({
        'v': 1,
        's': {for (final e in best.entries) e.key.name: e.value},
      });

  static SentenceBook decode(String? raw) {
    if (raw == null) return const SentenceBook();
    try {
      final j = jsonDecode(raw);
      final s = j is Map ? j['s'] : null;
      if (s is! Map) return const SentenceBook();
      final out = <SentenceLevel, int>{};
      for (final e in s.entries) {
        final l =
            SentenceLevel.values.where((x) => x.name == e.key).firstOrNull;
        final v = e.value;
        if (l != null && v is int && v >= 1 && v <= 3) out[l] = v;
      }
      return SentenceBook(out);
    } catch (_) {
      return const SentenceBook();
    }
  }
}
