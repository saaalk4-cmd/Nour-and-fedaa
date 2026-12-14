import 'dart:convert';

import 'qaida.dart';

/// «اكتب الحرف»: يتتبّع الطفل شكل الحرف بإصبعه، ونقيس كم غطّى من رسمه
/// وكم خرج عنه. محتوى لغوي بحت، بلا نص ديني.

/// أسماء الحروف بترتيب [arabicLetters].
const arabicLetterNames = [
  'ألف', 'باء', 'تاء', 'ثاء', 'جيم', 'حاء', 'خاء', 'دال', 'ذال', 'راء', //
  'زاي', 'سين', 'شين', 'صاد', 'ضاد', 'طاء', 'ظاء', 'عين', 'غين', 'فاء',
  'قاف', 'كاف', 'لام', 'ميم', 'نون', 'هاء', 'واو', 'ياء',
];

/// رسم الحرف على شبكة N×N تغطي مربع اللوحة (الإحداثيات من 0 إلى 1).
class TraceGrid {
  TraceGrid(this.n, List<bool> mask)
      : assert(mask.length == n * n),
        mask = List.unmodifiable(mask),
        total = mask.where((m) => m).length,
        _near = _dilate(n, mask, nearRadius * n),
        parts = _parts(n, mask);

  final int n;

  /// خلايا رسم الحرف.
  final List<bool> mask;

  /// عدد خلايا الرسم.
  final int total;

  /// الرسم ومعه هامش سماح حوله: اللمس فيه لا يُحسب خروجًا عن الحرف.
  final List<bool> _near;

  /// أجزاء الحرف المنفصلة (الجسم والنقاط)، كل جزء بأرقام خلاياه.
  /// الأجزاء الصغيرة جدًا (أثر تنعيم الحواف) لا تُعدّ.
  final List<List<int>> parts;

  /// نصف عرض أثر الإصبع الذي يُحسب تغطية (من ضلع اللوحة).
  static const coverRadius = 0.055;

  /// هامش السماح حول الرسم.
  static const nearRadius = 0.06;

  /// أصغر جزء يُعدّ (من مساحة اللوحة).
  static const minPart = 0.001;

  bool near(int i, int j) =>
      i >= 0 && j >= 0 && i < n && j < n && _near[j * n + i];

  static List<bool> _dilate(int n, List<bool> mask, double r) {
    final out = List<bool>.filled(n * n, false);
    final ri = r.ceil();
    final r2 = r * r;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        if (!mask[j * n + i]) continue;
        for (var dj = -ri; dj <= ri; dj++) {
          final y = j + dj;
          if (y < 0 || y >= n) continue;
          for (var di = -ri; di <= ri; di++) {
            final x = i + di;
            if (x < 0 || x >= n || di * di + dj * dj > r2) continue;
            out[y * n + x] = true;
          }
        }
      }
    }
    return out;
  }

  static List<List<int>> _parts(int n, List<bool> mask) {
    final seen = List<bool>.filled(n * n, false);
    final out = <List<int>>[];
    final min = (minPart * n * n).ceil();
    for (var s = 0; s < n * n; s++) {
      if (!mask[s] || seen[s]) continue;
      final part = <int>[];
      final stack = [s];
      seen[s] = true;
      while (stack.isNotEmpty) {
        final k = stack.removeLast();
        part.add(k);
        final i = k % n, j = k ~/ n;
        for (final (x, y) in [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)]) {
          if (x < 0 || y < 0 || x >= n || y >= n) continue;
          final q = y * n + x;
          if (mask[q] && !seen[q]) {
            seen[q] = true;
            stack.add(q);
          }
        }
      }
      if (part.length >= min) out.add(part);
    }
    return out;
  }
}

/// محاولة الطفل على حرف: ما غطّاه، وما خرج به عن الرسم.
class TraceAttempt {
  TraceAttempt(this.grid);

  final TraceGrid grid;
  final Set<int> _covered = {};
  int _points = 0;
  int _outside = 0;

  /// أقل تغطية للنجاح.
  static const passCoverage = 0.78;

  /// أكثر نسبة خروج عن الحرف مقبولة.
  static const maxOutside = 0.3;

  /// كل جزء (حتى النقطة) لا بد أن يُغطّى منه هذا القدر.
  static const partCoverage = 0.6;

  /// يضيف نقطة من أثر الإصبع (إحداثيات اللوحة من 0 إلى 1).
  void add(double x, double y) {
    final n = grid.n;
    final cx = x * n, cy = y * n;
    _points++;
    if (!grid.near(cx.floor(), cy.floor())) _outside++;
    final r = TraceGrid.coverRadius * n;
    final r2 = r * r;
    for (var j = (cy - r).floor(); j <= (cy + r).ceil(); j++) {
      if (j < 0 || j >= n) continue;
      for (var i = (cx - r).floor(); i <= (cx + r).ceil(); i++) {
        if (i < 0 || i >= n) continue;
        final dx = i + 0.5 - cx, dy = j + 0.5 - cy;
        if (dx * dx + dy * dy > r2) continue;
        final k = j * n + i;
        if (grid.mask[k]) _covered.add(k);
      }
    }
  }

  bool get isEmpty => _points == 0;

  /// نسبة ما غُطّي من رسم الحرف.
  double get coverage => grid.total == 0 ? 0 : _covered.length / grid.total;

  /// نسبة أثر الإصبع الذي وقع بعيدًا عن الحرف.
  double get outside => _points == 0 ? 0 : _outside / _points;

  /// كل أجزاء الحرف مغطّاة (فلا تُنسى النقاط).
  bool get allParts => grid.parts.every(
      (p) => p.where(_covered.contains).length >= p.length * partCoverage);

  bool get passed =>
      coverage >= passCoverage && outside <= maxOutside && allParts;

  /// من نجمة إلى ثلاث حسب الدقة؛ صفر قبل النجاح.
  int get stars {
    if (!passed) return 0;
    if (coverage >= 0.9 && outside <= 0.12) return 3;
    if (coverage >= 0.84 && outside <= 0.2) return 2;
    return 1;
  }
}

/// أفضل نجوم الطفل في كل حرف. يُحفظ على الجهاز فقط.
class TraceBook {
  const TraceBook([this.best = const {}]);

  final Map<String, int> best;

  static String key(int childId) => 'trace_$childId';

  int starsOf(String letter) => best[letter] ?? 0;

  /// عدد الحروف التي كتبها الطفل مرة على الأقل.
  int get done => best.length;

  /// يحفظ النتيجة إن كانت أفضل مما سبق.
  TraceBook record(String letter, int stars) {
    if (!arabicLetters.contains(letter) || stars < 1) return this;
    final s = stars.clamp(1, 3);
    if (s <= starsOf(letter)) return this;
    return TraceBook({...best, letter: s});
  }

  String encode() => jsonEncode({'v': 1, 's': best});

  /// يتجاهل أي بيانات تالفة أو حرف غير معروف.
  static TraceBook decode(String? raw) {
    if (raw == null || raw.isEmpty) return const TraceBook();
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return const TraceBook();
    }
    final s = j is Map ? j['s'] : null;
    if (s is! Map) return const TraceBook();
    final out = <String, int>{};
    for (final e in s.entries) {
      final k = e.key, v = e.value;
      if (k is! String || !arabicLetters.contains(k) || v is! int) continue;
      if (v < 1 || v > 3) continue;
      out[k] = v;
    }
    return TraceBook(out);
  }
}
