import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/entry_card.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/stars_won.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/word_search.dart';

/// المستوى الأول حسب العمر: الناشئة من السهل، والمراهقون من المتوسط.
SearchLevel searchLevelFor(AgeBand? band) =>
    band == AgeBand.murahiqun ? SearchLevel.medium : SearchLevel.easy;

/// رمز كل مستوى بلا كلمات: نبتة، فرع، شجرة (مثل باقي الألعاب).
String _levelIcon(SearchLevel l) => switch (l) {
      SearchLevel.easy => '🌱',
      SearchLevel.medium => '🌿',
      SearchLevel.hard => '🌳',
    };

const _paper = Color(0xFFE8F5F1);
const _teal = Color(0xFF168F80);
const _edge = Color(0xFFBDE0D8);

/// لون كل كلمة يجدها الطفل، في الشبكة وفي قائمة الكلمات.
const _marks = [
  Color(0xFFFFD166),
  Color(0xFF8EE3C8),
  Color(0xFFFFADAD),
  Color(0xFFA0C4FF),
  Color(0xFFCDB4FF),
  Color(0xFFFFC6A5),
  Color(0xFFB8E986),
  Color(0xFF9BF6FF),
];

Color _markOf(int i) => _marks[i % _marks.length];

/// أضيق خانة يصيبها الإصبع في الشبكة، وما حول الشبكة من إطارها.
const _finger = 24.0;
const _frame = 8.0;

/// الكلمة في القائمة، والصورة قبلها، وما حولهما في بطاقتها.
const _word = TextStyle(
    color: AppColors.navy,
    fontSize: 16,
    height: 1.5,
    fontWeight: FontWeight.w800);
const _picture = 21.0;
const _around = EdgeInsetsDirectional.fromSTEB(6, 0, 10, 0);
const _border = 1.5;
const _beside = 5.0;
const _gap = 6.0;

/// كيف تُكتب [words] فوق الشبكة: حجم الكلمة على الشاشة، وهل القائمة سطر واحد
/// يُسحب بالإصبع.
///
/// الحجم كما طلب صاحب الهاتف، أو أصغر حتى لا تعلو القائمة على [best]: ما يبقى لها
/// والشبكة بعرض الشاشة. ولا يقل في الخط الكبير عن المعتاد وربعه. فإن علت مع ذلك على
/// [most]، ما يبقى لها والخانة على قدر الإصبع، فهي سطر واحد.
({double size, bool oneLine}) _listOf(
    BuildContext context, List<HiddenWord> words, double width,
    {required double best, required double most}) {
  final usual = _word.fontSize!;
  final asked = MediaQuery.textScalerOf(context).scale(usual);
  final least = min(asked, usual * 1.25);
  // عرض كل كلمة بمقدار حجمها.
  final wide = [
    for (final w in words) textWidth(context, w.word, _word) / asked
  ];

  double height(double size, {bool oneLine = false}) {
    var lines = 1;
    var line = 0.0;
    for (final w in wide) {
      final chip =
          _around.horizontal + 2 * _border + _picture + _beside + w * size + 1;
      if (!oneLine && line > 0 && line + _gap + chip > width) {
        lines++;
        line = 0;
      }
      line += (line > 0 ? _gap : 0) + chip;
    }
    return lines * (size * _word.height! + textGrowth(context) + 2 * _border) +
        (lines - 1) * _gap;
  }

  double fitted({bool oneLine = false}) {
    var size = asked;
    while (size > least && height(size, oneLine: oneLine) > best) {
      size = max(least, size - 1);
    }
    return size;
  }

  final size = fitted();
  return height(size) <= most
      ? (size: size, oneLine: false)
      : (size: fitted(oneLine: true), oneLine: true);
}

/// مدخل «الكلمات المخفية» في قسم العربية للناشئة والمراهقين.
class WordSearchEntryTile extends StatelessWidget {
  const WordSearchEntryTile({super.key, this.compact = false});

  /// بطاقة صغيرة في صف المداخل.
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? EntryCard(
          tapKey: const Key('open_wordsearch'),
          color: _teal,
          emoji: '🔎',
          first: 'الكلمات',
          second: 'المخفية',
          onTap: () => context.push('/word-search'),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Tactile(
            tapKey: const Key('open_wordsearch'),
            color: _teal,
            onTap: () => context.push('/word-search'),
            child: const Row(
              children: [
                EmojiOrText('🔎', size: 34),
                SizedBox(width: 12),
                Expanded(
                  child: Text('أبحث عن الكلمات المخفية',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800)),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: Colors.white, size: 34),
              ],
            ),
          ),
        );
}

/// خانة النقطة [p] في شبكة [n]×[n] عرض خانتها [cell]، والعمود 0 أقصى اليمين.
SearchCell? _cellAt(Offset p, int n, double cell) {
  final r = (p.dy / cell).floor();
  final c = n - 1 - (p.dx / cell).floor();
  if (r < 0 || r >= n || c < 0 || c >= n) return null;
  return (r, c);
}

Offset _centerOf(SearchCell c, int n, double cell) =>
    Offset((n - 1 - c.$2) * cell + cell / 2, c.$1 * cell + cell / 2);

/// الخط من [from] نحو الإصبع عند [p]، على أقرب الاتجاهات الثمانية، داخل الشبكة.
List<SearchCell> _snap(SearchCell from, Offset p, int n, double cell) {
  final d = p - _centerOf(from, n, cell);
  if (d.distance < cell * 0.45) return [from];
  final oct = (atan2(d.dy, d.dx) / (pi / 4)).round();
  // على الشاشة: sx نحو اليمين وsy نحو الأسفل، والعمود يزيد نحو اليسار.
  final sx = cos(oct * pi / 4).round(), sy = sin(oct * pi / 4).round();
  final dr = sy, dc = -sx;
  final diagonal = sx != 0 && sy != 0;
  final along = (d.dx * sx + d.dy * sy) / (diagonal ? sqrt2 : 1);
  var k = (along / (diagonal ? cell * sqrt2 : cell)).round();
  while (k > 0) {
    final r = from.$1 + dr * k, c = from.$2 + dc * k;
    if (r >= 0 && r < n && c >= 0 && c < n) break;
    k--;
  }
  return [for (var i = 0; i <= k; i++) (from.$1 + dr * i, from.$2 + dc * i)];
}

/// «الكلمات المخفية»: شبكة حروف وكلمات موضوع واحد بصورها فوقها. الطفل يسحب
/// إصبعه على الكلمة من أول حرف إلى آخره (أو يلمس أول حرف ثم آخر حرف)، فتتلوّن
/// في الشبكة وفي القائمة. لا وقت ولا خسارة، والنجوم حسب التلميحات.
class WordSearchScreen extends ConsumerStatefulWidget {
  const WordSearchScreen({super.key, this.seed});

  /// للاختبارات والمعاينة: الشبكة نفسها في كل تشغيل.
  final int? seed;

  @override
  ConsumerState<WordSearchScreen> createState() => _WordSearchState();
}

class _WordSearchState extends ConsumerState<WordSearchScreen> {
  late final Random _rnd = widget.seed == null ? Random() : Random(widget.seed);
  WordSearchGame? _game;
  WordSearchBook? _book;

  /// أول خانة لمسها الطفل حين يلمس أول الكلمة ثم آخرها بدل السحب.
  SearchCell? _anchor;

  /// بداية السحب، والخط الذي يُسحب الآن.
  SearchCell? _dragFrom;
  List<SearchCell> _line = const [];

  /// خط لا كلمة فيه: يظهر بالأحمر لحظة ثم يختفي.
  List<SearchCell>? _miss;
  Timer? _missTimer;

  /// آخر كلمة وجدها، فتقفز بطاقتها في القائمة.
  int? _lastFound;

  @override
  void dispose() {
    _missTimer?.cancel();
    super.dispose();
  }

  WordSearchGame _deal(SearchLevel l, {Set<String> avoid = const {}}) =>
      WordSearchGame(WordSearchPuzzle.start(l, avoid: avoid, random: _rnd));

  void _start(SearchLevel l) {
    Sfx.play(SfxSound.step);
    _missTimer?.cancel();
    setState(() {
      _game = _deal(l, avoid: {if (_game case final g?) g.puzzle.theme.id});
      _anchor = null;
      _dragFrom = null;
      _line = const [];
      _miss = null;
      _lastFound = null;
    });
  }

  void _tapCell(SearchCell c, int? childId) {
    final g = _game;
    if (g == null || g.done) return;
    final a = _anchor;
    if (a == c) {
      setState(() => _anchor = null);
      return;
    }
    final line = a == null ? null : searchLine(a, c);
    if (line == null) {
      // أول الكلمة، أو خانة ليست على خط مستقيم مع الأولى: تصير هي البداية.
      Sfx.play(SfxSound.tap);
      setState(() => _anchor = c);
      return;
    }
    _anchor = null;
    _commit(line, childId);
  }

  void _dragStart(SearchCell c) {
    if (_game?.done ?? true) return;
    setState(() {
      _anchor = null;
      _dragFrom = c;
      _line = [c];
    });
  }

  void _dragMove(Offset p, int n, double cell) {
    final from = _dragFrom;
    if (from == null) return;
    final line = _snap(from, p, n, cell);
    if (line.length == _line.length && line.last == _line.last) return;
    setState(() => _line = line);
  }

  void _dragEnd(int? childId, {bool cancel = false}) {
    final line = _line;
    if (_dragFrom == null) return;
    setState(() {
      _dragFrom = null;
      _line = const [];
    });
    if (!cancel) _commit(line, childId);
  }

  void _commit(List<SearchCell> line, int? childId) {
    final g = _game;
    if (g == null) return;
    final (pick, i) = g.select(line);
    switch (pick) {
      case SearchPick.ignored:
        break;
      case SearchPick.found:
        Sfx.play(SfxSound.correct);
        _lastFound = i;
        if (g.done) {
          Sfx.play(SfxSound.cheer);
          if (childId != null) {
            final book = _book!.record(g.puzzle.level, g.stars);
            _book = book;
            ref
                .read(settingsRepositoryProvider)
                .write(WordSearchBook.key(childId), book.encode())
                .catchError((Object _) {});
          }
        }
      case SearchPick.miss:
        Sfx.play(SfxSound.tap);
        _missTimer?.cancel();
        _miss = line;
        _missTimer = Timer(const Duration(milliseconds: 450), () {
          if (mounted) setState(() => _miss = null);
        });
    }
    setState(() {});
  }

  void _hint() {
    final i = _game?.hint();
    if (i == null) return;
    Sfx.play(SfxSound.star);
    setState(() => _anchor = null);
  }

  @override
  Widget build(BuildContext context) {
    final kept = ref.watch(savedForChildProvider(WordSearchBook.key));
    const bar = _Bar();
    // المستوى الأول حسب العمر، وعليه نجومه من قبل: ننتظرهما قبل أول شبكة.
    if (_book == null && kept.unread) {
      return Scaffold(
        backgroundColor: _paper,
        appBar: bar,
        body: NotYet([kept]),
      );
    }
    final (child, saved) = kept.valueOrNull ?? (null, null);
    final book = _book ??= WordSearchBook.decode(saved);
    final g = _game ??= _deal(searchLevelFor(child?.band()));
    final p = g.puzzle;
    return Scaffold(
      backgroundColor: _paper,
      appBar: bar,
      body: ConfettiBurst(
        key: ValueKey('ws_confetti_${g.hashCode}_${g.done}'),
        play: g.done,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    for (final l in SearchLevel.values) ...[
                      Expanded(
                        child: _LevelChip(
                          level: l,
                          selected: l == p.level,
                          stars: book.starsOf(l),
                          onTap: () => _start(l),
                        ),
                      ),
                      if (l != SearchLevel.values.last)
                        const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
              _Banner(game: g, onHint: g.canHint ? _hint : null),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  // سحبة من حافة الشاشة «رجوع» عند الهاتف نفسه: الحروف بعيدة عنها.
                  final back = MediaQuery.systemGestureInsetsOf(context);
                  final edge = max(12.0, max(back.left, back.right) - _frame);
                  final widest = min(box.maxWidth - 2 * edge, 560.0);
                  // فوق القائمة 8 وتحتها 10، وتحت الشبكة ظلها.
                  final room = box.maxHeight - 26;
                  final (:size, :oneLine) = _listOf(
                      context, p.words, box.maxWidth - 24,
                      best: room - widest,
                      most: room - min(widest, p.size * _finger + 2 * _frame));
                  return Column(children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 10),
                      child: _Words(
                          game: g,
                          last: _lastFound,
                          size: size,
                          oneLine: oneLine),
                    ),
                    Expanded(
                      child: LayoutBuilder(builder: (context, box) {
                        // مربع بأكبر ما يتسع.
                        final side = max(0.0, min(widest, box.maxHeight - 8));
                        final board = max(0.0, side - 2 * _frame);
                        final cell = board / p.size;
                        return Center(
                          child: Container(
                            width: side,
                            height: side,
                            padding: const EdgeInsets.all(_frame - 2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: _edge, width: 2),
                              boxShadow: [
                                BoxShadow(
                                    color: _teal.withValues(alpha: 0.16),
                                    offset: const Offset(0, 6)),
                              ],
                            ),
                            child: _Board(
                              game: g,
                              side: board,
                              line: _line,
                              miss: _miss,
                              anchor: _anchor,
                              onTapCell: (c) => _tapCell(c, child?.id),
                              onDragStart: _dragStart,
                              onDragMove: (o) => _dragMove(o, p.size, cell),
                              onDragEnd: () => _dragEnd(child?.id),
                              onDragCancel: () =>
                                  _dragEnd(child?.id, cancel: true),
                            ),
                          ),
                        );
                      }),
                    ),
                  ]);
                }),
              ),
              // تحت الشبكة: كيف يلعب، وحين يجد الكلمات كلها نجومه وما بعدها.
              if (g.done)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: _DonePanel(
                    stars: g.stars,
                    onAgain: () => _start(p.level),
                    onHarder: p.level == SearchLevel.hard
                        ? null
                        : () => _start(SearchLevel.values[p.level.index + 1]),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: _How(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget implements PreferredSizeWidget {
  const _Bar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: const Text('الكلمات المخفية'),
      );
}

/// كيف يلعب، في سطر واحد: كل ما فوقه للشبكة.
class _How extends StatelessWidget {
  const _How();

  static const _text = 'اسحب إصبعك على كل كلمة تجدها';
  static const _style = TextStyle(
      color: AppColors.navy, fontSize: 15, fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Text(_text,
            key: const Key('ws_how'),
            textAlign: TextAlign.center,
            style: _style.copyWith(
                fontSize:
                    sizeToFit(context, const [_text], _style, box.maxWidth))),
      );
}

/// موضوع الشبكة، وكم كلمة وجد، وزر التلميح.
class _Banner extends StatelessWidget {
  const _Banner({required this.game, required this.onHint});

  final WordSearchGame game;
  final VoidCallback? onHint;

  @override
  Widget build(BuildContext context) {
    final theme = game.puzzle.theme;
    final total = game.puzzle.words.length;
    final found = game.found.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Row(
        children: [
          ExcludeSemantics(child: EmojiOrText(theme.emoji, size: 22)),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Text(theme.title,
                  key: const Key('ws_theme'),
                  style: nameStyle(
                      context,
                      theme.title,
                      const TextStyle(
                          color: AppColors.navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w800),
                      box.maxWidth)),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            container: true,
            label: 'وجدت ${displayDigits(found)} من ${displayDigits(total)}',
            child: ExcludeSemantics(
              child: Container(
                key: const Key('ws_count'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: found == total ? AppColors.leaf : _teal,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                    '${displayDigits(found)} من ${displayDigits(total)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: 'تلميح',
            button: true,
            enabled: onHint != null,
            excludeSemantics: true,
            onTap: onHint,
            child: Opacity(
              opacity: onHint == null ? 0.4 : 1,
              child: Tactile(
                tapKey: const Key('ws_hint'),
                color: const Color(0xFFFFF6D8),
                border: AppColors.gold,
                gradient: false,
                radius: 22,
                depth: 4,
                padding: const EdgeInsets.all(6),
                onTap: onHint,
                child: const EmojiOrText('💡', size: 22),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// الكلمات المخفية بصورها؛ ما وجده يتلوّن بلون خطّه في الشبكة.
class _Words extends StatelessWidget {
  const _Words({
    required this.game,
    required this.last,
    required this.size,
    required this.oneLine,
  });

  final WordSearchGame game;
  final int? last;

  /// حجم الكلمة على الشاشة.
  final double size;

  /// سطر واحد يُسحب، وأوله ما لم يجده بعد.
  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    final words = game.puzzle.words;
    final order = [for (var i = 0; i < words.length; i++) i];
    if (oneLine) {
      order.sort((a, b) {
        int found(int i) => game.found.containsKey(i) ? words.length : 0;
        return a + found(a) - b - found(b);
      });
    }
    final chips = [
      for (final i in order)
        _WordChip(
          key: ValueKey('ws_chip_${i}_${game.found.containsKey(i)}'),
          index: i,
          word: words[i],
          size: size,
          found: game.found.containsKey(i),
          pop: last == i,
        ),
    ];
    const edge = EdgeInsets.symmetric(horizontal: 12);
    return oneLine
        ? SingleChildScrollView(
            key: const Key('ws_words'),
            scrollDirection: Axis.horizontal,
            padding: edge,
            child: Row(spacing: _gap, children: chips),
          )
        : Padding(
            padding: edge,
            child: Wrap(
              key: const Key('ws_words'),
              alignment: WrapAlignment.center,
              spacing: _gap,
              runSpacing: _gap,
              children: chips,
            ),
          );
  }
}

class _WordChip extends StatelessWidget {
  const _WordChip({
    super.key,
    required this.index,
    required this.word,
    required this.size,
    required this.found,
    required this.pop,
  });

  final int index;
  final HiddenWord word;
  final double size;
  final bool found;
  final bool pop;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      key: Key('ws_word_$index'),
      // الهمزة فوق الألف أعلى من السطر بقليل: مكانها فوقه، ولا تصغر الشبكة تحته.
      padding: _around.add(EdgeInsets.only(top: textGrowth(context))),
      decoration: BoxDecoration(
        color: found ? _markOf(index) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:
            Border.all(color: found ? _markOf(index) : _edge, width: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // العلامة مكان الصورة: لا تعرض البطاقة، فلا تتحرك الشبكة تحتها.
          SizedBox(
            width: _picture,
            child: Center(
              child: found
                  ? const Icon(Icons.check_rounded,
                      color: AppColors.navy, size: _picture)
                  : EmojiOrText(word.emoji, size: 16),
            ),
          ),
          const SizedBox(width: _beside),
          Text(word.word,
              textScaler: TextScaler.noScaling,
              style: _word.copyWith(fontSize: size)),
        ],
      ),
    );
    return Semantics(
      label: found ? '${word.word}، وجدتها' : word.word,
      excludeSemantics: true,
      child: pop ? PopIn(child: chip) : chip,
    );
  }
}

/// الشبكة: حروف منفصلة بلا تشكيل، وتحتها خطوط الكلمات الملوّنة.
class _Board extends StatelessWidget {
  const _Board({
    required this.game,
    required this.side,
    required this.line,
    required this.miss,
    required this.anchor,
    required this.onTapCell,
    required this.onDragStart,
    required this.onDragMove,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final WordSearchGame game;
  final double side;
  final List<SearchCell> line;
  final List<SearchCell>? miss;
  final SearchCell? anchor;
  final ValueChanged<SearchCell> onTapCell;
  final ValueChanged<SearchCell> onDragStart;
  final ValueChanged<Offset> onDragMove;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    final p = game.puzzle;
    final n = p.size;
    final cell = side / n;
    // الحرف نصف خانته، ويأخذ منها أكثر مع الخط الكبير: الشبكة لا تكبر معه. وفوق
    // هذا القدر يلمس العريض («ض») جاره.
    final letter = cell * min(0.5 * textGrowth(context), 0.64);
    return GestureDetector(
      key: const Key('ws_board'),
      behavior: HitTestBehavior.opaque,
      // قارئ الشاشة يلمس الخانات نفسها (أول الكلمة ثم آخرها)، لا الشبكة كلها.
      excludeFromSemantics: true,
      // بداية السحب من حيث لمس الإصبع، لا من حيث تحرّك.
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: (d) {
        final c = _cellAt(d.localPosition, n, cell);
        if (c != null) onTapCell(c);
      },
      onPanStart: (d) {
        final c = _cellAt(d.localPosition, n, cell);
        if (c != null) onDragStart(c);
      },
      onPanUpdate: (d) => onDragMove(d.localPosition),
      onPanEnd: (_) => onDragEnd(),
      onPanCancel: onDragCancel,
      child: SizedBox(
        width: side,
        height: side,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MarksPainter(
                    game: game, line: line, miss: miss, anchor: anchor),
              ),
            ),
            for (var r = 0; r < n; r++)
              for (var c = 0; c < n; c++)
                Positioned(
                  left: (n - 1 - c) * cell,
                  top: r * cell,
                  width: cell,
                  height: cell,
                  child: Semantics(
                    key: Key('ws_cell_${r}_$c'),
                    button: true,
                    label: p.grid[r][c],
                    onTap: () => onTapCell((r, c)),
                    excludeSemantics: true,
                    child: Center(
                      child: Text(p.grid[r][c],
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                              color: AppColors.navy,
                              fontSize: letter,
                              height: 1.25,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter({
    required this.game,
    required this.line,
    required this.miss,
    required this.anchor,
  });

  final WordSearchGame game;
  final List<SearchCell> line;
  final List<SearchCell>? miss;
  final SearchCell? anchor;

  @override
  void paint(Canvas canvas, Size size) {
    final n = game.puzzle.size;
    final cell = size.width / n;
    // خطوط خفيفة بين الخانات.
    final rule = Paint()
      ..color = AppColors.navy.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, size.height), rule);
      canvas.drawLine(Offset(0, i * cell), Offset(size.width, i * cell), rule);
    }

    void stroke(List<SearchCell> cells, Color color) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = cell * 0.78
        ..strokeCap = StrokeCap.round;
      final a = _centerOf(cells.first, n, cell);
      if (cells.length == 1) {
        canvas.drawCircle(a, cell * 0.39, paint);
      } else {
        canvas.drawLine(a, _centerOf(cells.last, n, cell), paint);
      }
    }

    void ring(SearchCell c, Color color) {
      final o = _centerOf(c, n, cell);
      canvas.drawCircle(
          o, cell * 0.42, Paint()..color = color.withValues(alpha: 0.3));
      canvas.drawCircle(
          o,
          cell * 0.42,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(2, cell * 0.07));
    }

    for (final e in game.found.entries) {
      stroke(e.value, _markOf(e.key).withValues(alpha: 0.9));
    }
    // التلميح: حلقة ذهبية حول أول حرف في الكلمة حتى يجدها.
    for (final i in game.hinted) {
      if (!game.found.containsKey(i))
        ring(game.puzzle.places[i].first, AppColors.sun);
    }
    if (anchor case final a?) ring(a, _teal);
    if (miss case final m?)
      stroke(m, const Color(0xFFFF8A8A).withValues(alpha: 0.6));
    if (line.isNotEmpty) stroke(line, AppColors.sun.withValues(alpha: 0.55));
  }

  @override
  bool shouldRepaint(covariant _MarksPainter old) => true;
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.level,
    required this.selected,
    required this.stars,
    required this.onTap,
  });

  final SearchLevel level;
  final bool selected;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: switch (level) {
          SearchLevel.easy => 'سهل',
          SearchLevel.medium => 'متوسط',
          SearchLevel.hard => 'صعب',
        },
        selected: selected,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          tapKey: Key('ws_level_${level.name}'),
          color: selected ? _teal : Colors.white,
          gradient: selected,
          radius: 20,
          depth: 5,
          padding: const EdgeInsets.symmetric(vertical: 4),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmojiOrText(_levelIcon(level), size: 20),
              const SizedBox(height: 1),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 1; s <= 3; s++)
                    StarMark(
                        won: s <= stars,
                        size: 13,
                        empty: selected ? Colors.white : null),
                ],
              ),
            ],
          ),
        ),
      );
}

class _DonePanel extends StatelessWidget {
  const _DonePanel({
    required this.stars,
    required this.onAgain,
    required this.onHarder,
  });

  final int stars;
  final VoidCallback onAgain;
  final VoidCallback? onHarder;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('ws_done'),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F6DC),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.leaf, width: 2),
        ),
        child: Row(
          children: [
            const Mascot(size: 58, pose: MascotPose.cheer),
            const SizedBox(width: 6),
            Expanded(child: StarsWon(stars)),
            _PanelButton(
              key: const Key('ws_again'),
              icon: Icons.refresh_rounded,
              label: 'شبكة جديدة',
              color: AppColors.pink,
              onTap: onAgain,
            ),
            if (onHarder != null) ...[
              const SizedBox(width: 8),
              _PanelButton(
                key: const Key('ws_harder'),
                icon: Icons.trending_up_rounded,
                label: 'مستوى أصعب',
                color: _teal,
                onTap: onHarder!,
              ),
            ],
          ],
        ),
      );
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          color: color,
          radius: 40,
          depth: 6,
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Icon(icon, color: Colors.white, size: 30),
        ),
      );
}
