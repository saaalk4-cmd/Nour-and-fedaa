import 'dart:convert';
import 'dart:math';

import 'qaida.dart';

export 'qaida.dart' show arabicLetters;

/// مستويات «بالونات الحروف». المستوى الأول حسب العمر، ويختار الطفل غيره.
enum BalloonLevel {
  /// حروف مختلفة الشكل تمامًا، بالونات قليلة وبطيئة (من سنتين).
  easy(goal: 5, speed: 0.10, maxUp: 4, every: 1.6, size: 0.27),

  /// بين البالونات حروف تشبه المطلوب (ب ت ث، ج ح خ...).
  medium(goal: 6, speed: 0.13, maxUp: 5, every: 1.2, size: 0.23),

  /// الحرف بأشكاله: أول الكلمة ووسطها وآخرها ومنفصلًا.
  hard(goal: 8, speed: 0.16, maxUp: 6, every: 0.95, size: 0.21);

  const BalloonLevel({
    required this.goal,
    required this.speed,
    required this.maxUp,
    required this.every,
    required this.size,
  });

  /// كم بالونًا للحرف المطلوب يفرقعه الطفل لينتهي الدور.
  final int goal;

  /// سرعة الصعود: جزء من ارتفاع الملعب في الثانية.
  final double speed;

  /// أكثر عدد من البالونات في الجو معًا.
  final int maxUp;

  /// الثواني بين بالون والذي بعده (تقريبًا).
  final double every;

  /// عرض البالون: جزء من عرض الملعب.
  final double size;

  bool get lookAlikes => this != easy;
  bool get forms => this == hard;
}

/// حروف السهل: شكل كل منها واضح ومعروف للصغار.
const _easyTargets = [
  'ا', 'ب', 'ج', 'د', 'ر', 'س', 'ص', 'ع', 'ف', 'ك', 'ل', 'م', 'ن', 'ه', //
  'و', 'ي',
];

/// حروف يتشابه رسمها، والفرق غالبًا في النقاط.
const _families = [
  ['ب', 'ت', 'ث', 'ن', 'ي'],
  ['ج', 'ح', 'خ'],
  ['د', 'ذ'],
  ['ر', 'ز'],
  ['س', 'ش'],
  ['ص', 'ض'],
  ['ط', 'ظ'],
  ['ع', 'غ'],
  ['ف', 'ق'],
];

/// الحروف التي تشبه [letter] (بدونه).
List<String> lookAlikesOf(String letter) => [
      for (final f in _families)
        if (f.contains(letter)) ...f.where((x) => x != letter),
    ];

/// حروف لا تتصل بما بعدها، فلها شكلان فقط.
const _nonJoining = {'ا', 'د', 'ذ', 'ر', 'ز', 'و'};

/// أشكال الحرف بالتطويل (ـ): منفصلًا، وأول الكلمة، ووسطها، وآخرها.
List<String> formsOf(String letter) => _nonJoining.contains(letter)
    ? [letter, 'ـ$letter']
    : [letter, '$letterـ', 'ـ$letterـ', 'ـ$letter'];

/// عدد ألوان البالونات (الألوان نفسها في الواجهة).
const balloonColors = 6;

class Balloon {
  Balloon({
    required this.id,
    required this.glyph,
    required this.target,
    required this.x,
    required this.y,
    required this.color,
    required this.phase,
  });

  final int id;

  /// ما يُكتب على البالون: حرف، أو حرف بأحد أشكاله في الصعب.
  final String glyph;

  /// عليه الحرف المطلوب.
  final bool target;

  /// منتصف البالون أفقيًا: جزء من عرض الملعب.
  final double x;

  /// منتصف البالون رأسيًا: جزء من ارتفاع الملعب (0 أعلاه، ويبدأ تحت 1).
  double y;

  final int color;

  /// بداية تمايله يمينًا ويسارًا، حتى لا تتمايل البالونات معًا.
  final double phase;

  /// متى فُرقع (بساعة الدور).
  double? poppedAt;

  /// متى لمسه الطفل خطأً (فيهتز ولا ينفجر).
  double? wrongAt;

  bool get popped => poppedAt != null;
}

enum PopResult { ignored, hit, miss }

/// دور واحد: حرف مطلوب، وبالونات تصعد، والطفل يفرقع بالونات الحرف.
/// لا عقاب: البالون الذي يطير يعود غيره، واللمسة الخطأ تهز البالون فقط.
class BalloonRound {
  BalloonRound({
    required this.level,
    required this.letter,
    Random? random,
  }) : _rnd = random ?? Random() {
    // لا يبدأ الملعب فارغًا: بالون مطلوب قريب، وآخر خلفه.
    _spawn(y: 0.95, target: true);
    _spawn(y: 1.2, target: false);
    _next = level.every;
  }

  /// يختار حرفًا يناسب المستوى، غير [avoid] (حرف الدور السابق).
  factory BalloonRound.start(BalloonLevel level,
      {String? avoid, Random? random}) {
    final rnd = random ?? Random();
    final pool = [
      for (final l in level == BalloonLevel.easy ? _easyTargets : arabicLetters)
        if (l != avoid) l,
    ];
    return BalloonRound(
        level: level, letter: pool[rnd.nextInt(pool.length)], random: rnd);
  }

  /// مدة انفجار البالون على الشاشة (ثوانٍ).
  static const popTime = 0.45;

  /// مدة اهتزاز البالون الخطأ.
  static const shakeTime = 0.45;

  final BalloonLevel level;
  final String letter;
  final Random _rnd;

  final List<Balloon> balloons = [];
  double clock = 0;
  double _next = 0;
  int _ids = 0;

  /// عدد البالونات المتتالية التي ليست الحرف المطلوب.
  int _othersInRow = 0;
  int _lastColor = -1;

  int hits = 0;
  int misses = 0;

  bool get done => hits >= level.goal;

  int get stars => starsFor(misses);

  /// ثلاث نجوم لمن أخطأ مرة أو لا شيء، واثنتان حتى ثلاث مرات.
  static int starsFor(int misses) => misses <= 1
      ? 3
      : misses <= 3
          ? 2
          : 1;

  /// أشكال الحرف المطلوب التي قد تظهر في هذا المستوى.
  List<String> get targetGlyphs => level.forms ? formsOf(letter) : [letter];

  Iterable<Balloon> get _flying => balloons.where((b) => !b.popped);

  /// يحرّك الملعب [dt] ثانية.
  void tick(double dt) {
    if (dt <= 0) return;
    // بعد توقف الشاشة (مكالمة، أو خروج من التطبيق) لا تقفز البالونات.
    dt = min(dt, 0.1);
    clock += dt;
    for (final b in _flying) {
      b.y -= level.speed * dt;
    }
    balloons.removeWhere(
        (b) => b.popped ? clock - b.poppedAt! > popTime : b.y < -0.3);
    if (done) return;
    if (clock >= _next && _flying.length < level.maxUp) {
      _spawn();
      _next = clock + level.every * (0.8 + 0.4 * _rnd.nextDouble());
    }
  }

  /// لمسة الطفل على البالون [id].
  PopResult pop(int id) {
    if (done) return PopResult.ignored;
    Balloon? b;
    for (final x in balloons) {
      if (x.id == id) b = x;
    }
    if (b == null || b.popped) return PopResult.ignored;
    if (b.target) {
      b.poppedAt = clock;
      hits++;
      return PopResult.hit;
    }
    // الخطأ يُحسب مرة واحدة لكل بالون، مهما لمسه الطفل.
    if (b.wrongAt == null) misses++;
    b.wrongAt = clock;
    return PopResult.miss;
  }

  void _spawn({double y = 1.2, bool? target}) {
    // إن لم يبقَ في الجو بالون مطلوب، أو جاء بالونان غيره متتاليان،
    // فالقادم مطلوب حتمًا: لا ينتظر الطفل طويلًا.
    final t = target ??
        (!_flying.any((b) => b.target) ||
            _othersInRow >= 2 ||
            _rnd.nextDouble() < 0.4);
    _othersInRow = t ? 0 : _othersInRow + 1;
    final glyph = t ? _pick(targetGlyphs) : _distractor();
    balloons.add(Balloon(
      id: _ids++,
      glyph: glyph,
      target: t,
      x: _freeX(y),
      y: y,
      color: _color(),
      phase: _rnd.nextDouble() * pi * 2,
    ));
  }

  String _distractor() {
    final alike = level.lookAlikes ? lookAlikesOf(letter) : const <String>[];
    final family = {letter, ...lookAlikesOf(letter)};
    final others = [
      for (final l in arabicLetters)
        if (!family.contains(l)) l,
    ];
    final l =
        alike.isNotEmpty && _rnd.nextBool() ? _pick(alike) : _pick(others);
    return level.forms ? _pick(formsOf(l)) : l;
  }

  /// موضع أفقي لبالون يولد عند [y] لا يغطي فيه بالونًا قريبًا منه رأسيًا:
  /// يُختار عشوائيًا من الأماكن الخالية فقط. وإن ضاق المكان يُترك شرط
  /// أبعدها رأسيًا أولًا، وأقربها مضمون دائمًا (عرض بالون واحد أقل من نصف
  /// المدى). البالون الذي فُرقع لا يشغل مكانًا.
  double _freeX(double y) {
    final near = [
      for (final b in balloons)
        if (!b.popped && (b.y - y).abs() < overlapY) b,
    ]..sort((a, b) => (a.y - y).abs().compareTo((b.y - y).abs()));
    for (var n = near.length; n >= 0; n--) {
      final spans =
          freeSpans([for (final b in near.take(n)) b.x], level.size + swayGap);
      final total = spans.fold(0.0, (t, s) => t + s.$2 - s.$1);
      if (total <= 0) continue;
      var r = _rnd.nextDouble() * total;
      for (final (a, b) in spans) {
        if (r <= b - a) return a + r;
        r -= b - a;
      }
      return spans.last.$2;
    }
    return minX + _rnd.nextDouble() * (maxX - minX);
  }

  /// مدى مركز البالون أفقيًا (كسر من عرض السماء).
  static const minX = 0.14;
  static const maxX = 0.86;

  /// هامش التمايل: كل بالون يتمايل 0.015 يمينًا ويسارًا.
  static const swayGap = 0.04;

  /// أقصى فرق رأسي (كسر من ارتفاع السماء) قد يتلاقى فيه جسما بالونين
  /// على شاشة قصيرة.
  static const overlapY = 0.32;

  /// أجزاء [minX, maxX] البعيدة بمقدار [gap] على الأقل عن كل مركز في [xs].
  static List<(double, double)> freeSpans(List<double> xs, double gap) {
    var spans = [(minX, maxX)];
    for (final x in xs) {
      final a = x - gap, b = x + gap;
      spans = [
        for (final (s, e) in spans) ...[
          if (a > s) (s, min(e, a)),
          if (b < e) (max(s, b), e),
        ],
      ].where((p) => p.$2 > p.$1).toList();
    }
    return spans;
  }

  int _color() {
    var c = _rnd.nextInt(balloonColors);
    if (c == _lastColor) c = (c + 1) % balloonColors;
    _lastColor = c;
    return c;
  }

  T _pick<T>(List<T> xs) => xs[_rnd.nextInt(xs.length)];
}

/// أفضل نجوم الطفل في كل مستوى. يُحفظ على الجهاز فقط ويُحذف مع الطفل.
class BalloonBook {
  const BalloonBook([this.best = const {}]);

  final Map<BalloonLevel, int> best;

  static String key(int childId) => 'balloons_$childId';

  int starsOf(BalloonLevel l) => best[l] ?? 0;

  BalloonBook record(BalloonLevel l, int stars) {
    final s = stars.clamp(1, 3);
    if (s <= starsOf(l)) return this;
    return BalloonBook({...best, l: s});
  }

  String encode() => jsonEncode({
        'v': 1,
        's': {for (final e in best.entries) e.key.name: e.value}
      });

  static BalloonBook decode(String? raw) {
    if (raw == null || raw.isEmpty) return const BalloonBook();
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return const BalloonBook();
    }
    final s = j is Map ? j['s'] : null;
    if (s is! Map) return const BalloonBook();
    final out = <BalloonLevel, int>{};
    for (final l in BalloonLevel.values) {
      final v = s[l.name];
      if (v is int && v >= 1 && v <= 3) out[l] = v;
    }
    return BalloonBook(out);
  }
}
