import 'dart:convert';
import 'dart:math';

import 'balloon_game.dart' show lookAlikesOf;
import 'letter_sounds.dart';
import 'qaida.dart';

/// «ركّب اسم الصورة»: صورة، والطفل يركّب اسمها بلمس حروفه بالترتيب.
/// الكلمات وصورها هي كلمات دروس الحروف في منهج البراعم نفسها
/// (tool/gen_buraem_year.py)، وصوت كل كلمة مقطع حرفها الأول
/// («بَطَّةٌ... بَ، بَ، بَ. بَطَّةٌ!»). محتوى لغوي بحت، بلا نص ديني.
class PictureWord {
  const PictureWord(this.emoji, this.voweled, this.soundOf);

  final String emoji;

  /// الكلمة مشكولة كما في الدرس: «بَطَّةٌ».
  final String voweled;

  /// الحرف الذي يُسمع مقطعه، والكلمة تبدأ بصوته.
  final String soundOf;

  /// الكلمة بلا تشكيل، وهي ما يُركَّب.
  String get word => voweled.replaceAll(RegExp('[ً-ْ]'), '');

  List<String> get letters => word.split('');

  String? get clip => letterSoundClip(soundOf);
}

/// كلمات حروف البراعم الثماني والعشرون بصورها.
const pictureWords = [
  PictureWord('🍌', 'مَوْزٌ', 'م'),
  PictureWord('🦆', 'بَطَّةٌ', 'ب'),
  PictureWord('🐻', 'دُبٌّ', 'د'),
  PictureWord('🍎', 'تُفَّاحٌ', 'ت'),
  PictureWord('🐝', 'نَحْلَةٌ', 'ن'),
  PictureWord('🦋', 'فَرَاشَةٌ', 'ف'),
  PictureWord('🐟', 'سَمَكَةٌ', 'س'),
  PictureWord('🍋', 'لَيْمُونٌ', 'ل'),
  PictureWord('🪶', 'رِيشَةٌ', 'ر'),
  PictureWord('⚽', 'كُرَةٌ', 'ك'),
  PictureWord('🎁', 'هَدِيَّةٌ', 'ه'),
  PictureWord('🌹', 'وَرْدَةٌ', 'و'),
  PictureWord('✋', 'يَدٌ', 'ي'),
  PictureWord('🐪', 'جَمَلٌ', 'ج'),
  PictureWord('☀️', 'شَمْسٌ', 'ش'),
  PictureWord('🦒', 'زَرَافَةٌ', 'ز'),
  PictureWord('🐇', 'أَرْنَبٌ', 'ا'),
  PictureWord('🐎', 'حِصَانٌ', 'ح'),
  PictureWord('🐑', 'خَرُوفٌ', 'خ'),
  PictureWord('🌽', 'ذُرَةٌ', 'ذ'),
  PictureWord('🚀', 'صَارُوخٌ', 'ص'),
  PictureWord('🐸', 'ضِفْدَعٌ', 'ض'),
  PictureWord('✈️', 'طَائِرَةٌ', 'ط'),
  PictureWord('✉️', 'ظَرْفٌ', 'ظ'),
  PictureWord('🍇', 'عِنَبٌ', 'ع'),
  PictureWord('☁️', 'غَيْمَةٌ', 'غ'),
  PictureWord('🌙', 'قَمَرٌ', 'ق'),
  PictureWord('🦊', 'ثَعْلَبٌ', 'ث'),
];

/// مستويات اللعبة: طول الكلمة، وحروف زائدة بين الحروف.
enum WordLevel {
  /// كلمات من حرفين أو ثلاثة، وحروفها وحدها.
  easy(extra: 0),

  /// كلمات من أربعة حروف، ومعها حرف زائد.
  medium(extra: 1),

  /// الكلمات الطويلة، ومعها حرفان يشبهان حروفها (ب ت ث، ة ه).
  hard(extra: 2);

  const WordLevel({required this.extra});

  /// عدد الحروف الزائدة بين حروف الكلمة.
  final int extra;

  bool fits(PictureWord w) => switch (this) {
        easy => w.letters.length <= 3,
        medium => w.letters.length == 4,
        hard => w.letters.length >= 4,
      };
}

class WordTile {
  WordTile(this.id, this.letter);

  final int id;
  final String letter;

  /// وُضع في مكانه من الكلمة.
  bool used = false;
}

enum TileResult { ignored, right, wrong, word }

/// دور من خمس كلمات.
class WordRound {
  WordRound({
    required this.level,
    required List<PictureWord> words,
    Random? random,
    this.shuffle = true,
  })  : words = List.unmodifiable(words),
        _rnd = random ?? Random() {
    _deal();
  }

  /// كلمات جديدة للمستوى، غير كلمات الدور السابق [avoid] قدر الإمكان.
  factory WordRound.start(WordLevel level,
      {Set<String> avoid = const {}, Random? random, bool shuffle = true}) {
    final rnd = random ?? Random();
    final pool = [
      for (final w in pictureWords)
        if (level.fits(w)) w,
    ];
    final fresh = [
      for (final w in pool)
        if (!avoid.contains(w.word)) w,
    ];
    final from = fresh.length >= perRound ? fresh : pool;
    final picked = [...from]..shuffle(rnd);
    return WordRound(
        level: level,
        words: picked.take(perRound).toList(),
        random: rnd,
        shuffle: shuffle);
  }

  static const perRound = 5;

  final WordLevel level;
  final List<PictureWord> words;
  final bool shuffle;
  final Random _rnd;

  int index = 0;

  /// كم حرفًا وُضع من الكلمة الحالية.
  int filled = 0;
  int misses = 0;
  List<WordTile> tiles = const [];

  /// الحروف الزائدة التي لُمست خطأً في هذه الكلمة (الخطأ يُحسب مرة لكل حرف).
  final _wrong = <int>{};

  PictureWord get current => words[index];
  bool get wordDone => filled == current.letters.length;
  bool get done => index == words.length - 1 && wordDone;

  /// الكلمات المكتملة.
  int get solved => index + (wordDone ? 1 : 0);

  int get stars => starsFor(misses);

  static int starsFor(int misses) => misses <= 1
      ? 3
      : misses <= 4
          ? 2
          : 1;

  /// لمسة الطفل على الحرف [id].
  TileResult tap(int id) {
    if (wordDone) return TileResult.ignored;
    WordTile? t;
    for (final x in tiles) {
      if (x.id == id) t = x;
    }
    if (t == null || t.used) return TileResult.ignored;
    if (t.letter == current.letters[filled]) {
      t.used = true;
      filled++;
      return wordDone ? TileResult.word : TileResult.right;
    }
    if (_wrong.add(id)) misses++;
    return TileResult.wrong;
  }

  /// الكلمة التالية بعد اكتمال هذه.
  void next() {
    if (!wordDone || done) return;
    index++;
    filled = 0;
    _deal();
  }

  void _deal() {
    _wrong.clear();
    final word = current.letters;
    final extra = _extras(word);
    final all = [...word, ...extra];
    tiles = [for (var i = 0; i < all.length; i++) WordTile(i, all[i])];
    if (shuffle) tiles.shuffle(_rnd);
  }

  /// حروف زائدة ليست في الكلمة: في الصعب تشبه حروفها.
  List<String> _extras(List<String> word) {
    if (level.extra == 0) return const [];
    final inWord = word.toSet();
    final alike = <String>{
      if (level == WordLevel.hard) ...[
        for (final l in word) ...lookAlikesOf(l),
        if (inWord.contains('ة')) ...['ه', 'ت'],
      ],
    }.difference(inWord).toList()
      ..shuffle(_rnd);
    final others = [
      for (final l in arabicLetters)
        if (!inWord.contains(l) && !alike.contains(l)) l,
    ]..shuffle(_rnd);
    return [...alike, ...others].take(level.extra).toList();
  }
}

/// أفضل نجوم الطفل في كل مستوى. يُحفظ على الجهاز فقط ويُحذف مع الطفل.
class WordBook {
  const WordBook([this.best = const {}]);

  final Map<WordLevel, int> best;

  static String key(int childId) => 'words_$childId';

  int starsOf(WordLevel l) => best[l] ?? 0;

  WordBook record(WordLevel l, int stars) {
    if (stars < 1 || stars <= starsOf(l)) return this;
    return WordBook({...best, l: min(stars, 3)});
  }

  String encode() => jsonEncode({
        'v': 1,
        's': {for (final e in best.entries) e.key.name: e.value},
      });

  static WordBook decode(String? raw) {
    if (raw == null) return const WordBook();
    try {
      final j = jsonDecode(raw);
      final s = j is Map ? j['s'] : null;
      if (s is! Map) return const WordBook();
      final out = <WordLevel, int>{};
      for (final e in s.entries) {
        final l = WordLevel.values.where((x) => x.name == e.key).firstOrNull;
        final v = e.value;
        if (l != null && v is int && v >= 1 && v <= 3) out[l] = v;
      }
      return WordBook(out);
    } catch (_) {
      return const WordBook();
    }
  }
}
