import 'dart:convert';
import 'dart:math';

/// «لعبة الذاكرة»: بطاقات مقلوبة، يقلب الطفل اثنتين ليجد كل صورتين متشابهتين.
/// الصور من رسوم الحديقة (بلا أشخاص ولا كتابة)، فلا نص ديني فيها.

/// صور البطاقات: ملصقات الحديقة.
const memoryFaces = [
  'apple', 'blossom', 'bunny', 'fountain', 'lantern', 'lemon', //
  'olive', 'palm', 'roses', 'sunflower', 'tulips', 'birdhouse',
];

String memoryFaceAsset(String face) => 'assets/brand/garden/$face.webp';

enum MemoryLevel {
  easy(3, 3),
  medium(6, 3),
  hard(8, 4);

  const MemoryLevel(this.pairs, this.columns);

  final int pairs;
  final int columns;

  int get cards => pairs * 2;
}

/// ما حدث بعد لمس بطاقة.
enum FlipResult { ignored, first, match, mismatch }

/// جولة واحدة: ترتيب البطاقات وما انكشف منها.
class MemoryRound {
  MemoryRound(this.level, this.cards) : assert(cards.length == level.cards);

  /// جولة جديدة بصور مختارة وترتيب مخلوط ([random] ثابت في الاختبارات).
  factory MemoryRound.deal(MemoryLevel level,
      {Random? random, bool shuffle = true}) {
    final r = random ?? Random();
    final faces = [...memoryFaces];
    if (shuffle) faces.shuffle(r);
    final picked = faces.take(level.pairs).toList();
    final cards = [...picked, ...picked];
    if (shuffle) cards.shuffle(r);
    return MemoryRound(level, cards);
  }

  final MemoryLevel level;
  final List<String> cards;
  final Set<int> matched = {};

  /// البطاقات المكشوفة التي لم تُحسم بعد (واحدة أو اثنتان).
  final List<int> open = [];

  /// عدد المحاولات (كل بطاقتين محاولة).
  int moves = 0;

  bool isUp(int i) => matched.contains(i) || open.contains(i);

  /// بطاقتان مختلفتان مكشوفتان تنتظران الإغلاق.
  bool get waiting => open.length == 2;

  bool get done => matched.length == cards.length;

  FlipResult flip(int i) {
    if (i < 0 || i >= cards.length || waiting || isUp(i)) {
      return FlipResult.ignored;
    }
    open.add(i);
    if (open.length == 1) return FlipResult.first;
    moves++;
    final a = open[0], b = open[1];
    if (cards[a] == cards[b]) {
      matched.addAll(open);
      open.clear();
      return FlipResult.match;
    }
    return FlipResult.mismatch;
  }

  /// يغلق البطاقتين المختلفتين.
  void hideOpen() => open.clear();

  /// النجوم حسب عدد المحاولات (أقلها عدد الأزواج).
  int get stars => starsFor(moves, level.pairs);

  static int starsFor(int moves, int pairs) {
    if (moves <= (pairs * 1.5).ceil()) return 3;
    if (moves <= (pairs * 2.2).ceil()) return 2;
    return 1;
  }
}

/// أفضل نجوم الطفل في كل مستوى. يُحفظ على الجهاز فقط.
class MemoryBook {
  const MemoryBook([this.best = const {}]);

  final Map<MemoryLevel, int> best;

  static String key(int childId) => 'memory_$childId';

  int starsOf(MemoryLevel l) => best[l] ?? 0;

  MemoryBook record(MemoryLevel l, int stars) {
    final s = stars.clamp(1, 3);
    if (s <= starsOf(l)) return this;
    return MemoryBook({...best, l: s});
  }

  String encode() => jsonEncode({
        'v': 1,
        's': {for (final e in best.entries) e.key.name: e.value}
      });

  static MemoryBook decode(String? raw) {
    if (raw == null || raw.isEmpty) return const MemoryBook();
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return const MemoryBook();
    }
    final s = j is Map ? j['s'] : null;
    if (s is! Map) return const MemoryBook();
    final out = <MemoryLevel, int>{};
    for (final l in MemoryLevel.values) {
      final v = s[l.name];
      if (v is int && v >= 1 && v <= 3) out[l] = v;
    }
    return MemoryBook(out);
  }
}
