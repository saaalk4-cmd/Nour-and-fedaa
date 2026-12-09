import '../../core/widgets/emoji3d.dart';
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/lesson.dart';

/// خلط عناصر الألعاب. يُطفأ في الاختبارات ليبقى الترتيب معروفًا.
class GameShuffle {
  static bool enabled = true;

  static List<int> order(int n, [Random? r]) {
    final idx = List<int>.generate(n, (i) => i);
    if (!enabled) return idx;
    final rnd = r ?? Random();
    // نضمن ألا يبقى الترتيب كما هو (وإلا صار اللغز محلولًا).
    do {
      idx.shuffle(rnd);
    } while (n > 1 && _sorted(idx));
    return idx;
  }

  static bool _sorted(List<int> l) {
    for (var i = 0; i < l.length; i++) {
      if (l[i] != i) return false;
    }
    return true;
  }
}

/// تخطيط مشترك للألعاب: السؤال (لغير البراعم)، ساحة اللعب، ثم «أحسنت» و«التالي».
class _GameFrame extends StatelessWidget {
  const _GameFrame({
    required this.title,
    required this.textFree,
    required this.solved,
    required this.child,
    this.next,
  });

  final String? title;
  final bool textFree;
  final bool solved;
  final Widget child;
  final Widget? next;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!textFree && title != null) ...[
                      Text(title!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 24,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                    ],
                    child,
                  ],
                ),
              ),
            ),
            if (solved)
              PopIn(
                child: Row(
                  key: const Key('game_done'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Mascot(size: 72, pose: MascotPose.clap),
                    const SizedBox(width: 8),
                    Text(textFree ? '⭐' : 'أحسنت!',
                        style: const TextStyle(
                            color: AppColors.leaf,
                            fontSize: 28,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
              child: SizedBox(height: 72, child: next),
            ),
          ],
        ),
      );
}

/// بلاطة لعب صغيرة: رمز كبير أو كلمة.
Widget _tile(
  String text, {
  required Key key,
  required Color color,
  required VoidCallback? onTap,
  Color? border,
  double size = 34,
  String? font,
}) =>
    Tactile(
      tapKey: key,
      color: color,
      gradient: false,
      radius: 20,
      depth: 5,
      sound: false,
      border: border,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      onTap: onTap,
      child: Center(
        child: EmojiOrText(text,
            size: size,
            style: TextStyle(
                fontFamily: font,
                height: font == null ? 1.2 : 1.9,
                color: AppColors.navy,
                fontWeight: FontWeight.w800)),
      ),
    );

// ───────────────────────────── توصيل الأزواج

/// يلمس الطفل عنصرًا من اليمين ثم ما يقابله من اليسار.
class MatchStepView extends StatefulWidget {
  const MatchStepView({
    super.key,
    required this.step,
    required this.textFree,
    required this.onSolved,
    this.next,
  });

  final LessonStep step;
  final bool textFree;
  final VoidCallback onSolved;
  final Widget? next;

  @override
  State<MatchStepView> createState() => _MatchStepViewState();
}

class _MatchStepViewState extends State<MatchStepView> {
  late final List<int> _rightOrder =
      GameShuffle.order(widget.step.pairs.length);
  final Set<int> _done = {};
  int? _picked;
  int _wrongTick = 0;
  int? _wrongRight;

  void _pickLeft(int i) {
    if (_done.contains(i)) return;
    Sfx.play(SfxSound.tap);
    setState(() => _picked = i);
  }

  void _pickRight(int j) {
    final p = _picked;
    if (p == null || _done.contains(j)) return;
    if (p == j) {
      Sfx.play(SfxSound.correct);
      setState(() {
        _done.add(j);
        _picked = null;
      });
      if (_done.length == widget.step.pairs.length) widget.onSolved();
    } else {
      Sfx.play(SfxSound.wrong);
      setState(() {
        _wrongTick++;
        _wrongRight = j;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairs = widget.step.pairs;
    Color colorFor(int i, {required bool left}) => _done.contains(i)
        ? const Color(0xFFDDF2D6)
        : (left && _picked == i)
            ? const Color(0xFFFBEBC8)
            : Colors.white;
    return _GameFrame(
      title: widget.step.question ?? 'وصّل كل شيء بما يناسبه',
      textFree: widget.textFree,
      solved: _done.length == pairs.length,
      next: widget.next,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(children: [
              for (var i = 0; i < pairs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _tile(
                    pairs[i].$1,
                    key: Key('match_a_$i'),
                    color: colorFor(i, left: true),
                    border: _picked == i ? AppColors.gold : null,
                    onTap: () => _pickLeft(i),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(children: [
              for (final j in _rightOrder)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Shake(
                    trigger: _wrongRight == j ? _wrongTick : 0,
                    child: _tile(
                      pairs[j].$2,
                      key: Key('match_b_$j'),
                      color: colorFor(j, left: false),
                      size: pairs[j].$2.characters.length > 3 ? 22 : 34,
                      onTap: () => _pickRight(j),
                    ),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── الترتيب

/// يلمس الطفل العناصر بترتيبها الصحيح فتنتقل إلى الخانات بالأعلى.
/// إن لم تُعطَ عناصر فالعناصر آيات السورة من نصها الموثّق.
class OrderStepView extends ConsumerWidget {
  const OrderStepView({
    super.key,
    required this.step,
    required this.textFree,
    required this.onSolved,
    this.next,
  });

  final LessonStep step;
  final bool textFree;
  final VoidCallback onSolved;
  final Widget? next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (step.items.isNotEmpty) {
      return _OrderGame(
        items: step.items,
        pictures: step.pictures,
        title: step.question ?? 'رتّب بالترتيب الصحيح',
        textFree: textFree,
        onSolved: onSolved,
        next: next,
      );
    }
    final s = ref.watch(surahProvider(step.surah));
    return s.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(
        child: IconButton.filled(
          key: const Key('order_retry'),
          iconSize: 40,
          onPressed: () => ref.invalidate(surahProvider(step.surah)),
          icon: const Icon(Icons.refresh),
        ),
      ),
      data: (surah) => _OrderGame(
        items: [
          for (final a in surah.ayahs.take(step.count))
            '${a.text} ﴿${displayDigits(a.numberInSurah)}﴾',
        ],
        title: step.question ?? 'رتّب آيات ${surah.name}',
        textFree: textFree,
        quran: true,
        onSolved: onSolved,
        next: next,
      ),
    );
  }
}

class _OrderGame extends StatefulWidget {
  const _OrderGame({
    required this.items,
    required this.title,
    required this.textFree,
    required this.onSolved,
    this.pictures = const [],
    this.quran = false,
    this.next,
  });

  final List<String> items;

  /// صورة لكل عنصر (نفس الترتيب): لو موجودة، اللعبة بطاقات صور كبيرة.
  final List<String> pictures;
  final String title;
  final bool textFree;
  final bool quran;
  final VoidCallback onSolved;
  final Widget? next;

  @override
  State<_OrderGame> createState() => _OrderGameState();
}

class _OrderGameState extends State<_OrderGame> {
  late final List<int> _pool = GameShuffle.order(widget.items.length);
  int _placed = 0;
  int _wrongTick = 0;
  int? _wrong;

  void _tap(int i) {
    if (i < _placed) return;
    if (i == _placed) {
      Sfx.play(SfxSound.correct);
      setState(() => _placed++);
      if (_placed == widget.items.length) widget.onSolved();
    } else {
      Sfx.play(SfxSound.wrong);
      setState(() {
        _wrongTick++;
        _wrong = i;
      });
    }
  }

  /// وجه بطاقة الصورة: الصورة كبيرة، واسمها تحتها (من غير كلام للصغار).
  Widget _face(int i, double w) => Padding(
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          Expanded(
            flex: 5,
            child: FittedBox(child: EmojiOrText(widget.pictures[i], size: 48)),
          ),
          if (!widget.textFree)
            Expanded(
              flex: 4,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: w - 16,
                    child: Text(widget.items[i],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 15,
                            height: 1.15,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ),
        ]),
      );

  /// لعبة الصور: خانات مرقّمة فوق، والبطاقات المخلوطة تحت. مكان البطاقة اللي
  /// اتحطت بيفضل فاضي، فالباقي ما يتحركش من تحت صباع الطفل.
  Widget _pictureBoard() => LayoutBuilder(builder: (context, c) {
        final items = widget.items;
        final w = min(150.0, (c.maxWidth - 20) / 3);
        final h = widget.textFree ? w : w * 1.2;
        // تلات بطاقات في السطر دايمًا، حتى على التابلت، فالسطور متوازنة.
        return Center(
            child: SizedBox(
          width: 3 * w + 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < items.length; i++)
                    Container(
                      key: Key('order_slot_$i'),
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        color: i < _placed
                            ? const Color(0xFFDDF2D6)
                            : AppColors.navy.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: i < _placed
                                ? AppColors.leaf
                                : AppColors.navy.withValues(alpha: 0.25),
                            width: 2),
                      ),
                      child: i < _placed
                          ? Stack(children: [
                              Positioned.fill(child: PopIn(child: _face(i, w))),
                              PositionedDirectional(
                                top: 4,
                                start: 4,
                                child: IconBubble(
                                  color: AppColors.leaf,
                                  size: 26,
                                  child: Text(displayDigits(i + 1),
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ])
                          : Center(
                              child: Text(displayDigits(i + 1),
                                  style: TextStyle(
                                      color:
                                          AppColors.navy.withValues(alpha: 0.3),
                                      fontSize: w * 0.4,
                                      fontWeight: FontWeight.w900)),
                            ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final i in _pool)
                    SizedBox(
                      width: w,
                      height: h,
                      child: i < _placed
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.navy.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(20),
                              ),
                            )
                          : Shake(
                              trigger: _wrong == i ? _wrongTick : 0,
                              child: Tactile(
                                tapKey: Key('order_item_$i'),
                                color: Colors.white,
                                gradient: false,
                                radius: 20,
                                depth: 5,
                                sound: false,
                                padding: EdgeInsets.zero,
                                onTap: () => _tap(i),
                                child: SizedBox(
                                    width: w,
                                    height: h - 5,
                                    child: _face(i, w)),
                              ),
                            ),
                    ),
                ],
              ),
            ],
          ),
        ));
      });

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (widget.pictures.isNotEmpty) {
      return _GameFrame(
        title: widget.title,
        textFree: widget.textFree,
        solved: _placed == items.length,
        next: widget.next,
        child: _pictureBoard(),
      );
    }
    final font = widget.quran ? 'AmiriQuran' : null;
    final size =
        widget.quran ? 22.0 : (items.first.characters.length > 3 ? 22.0 : 34.0);
    return _GameFrame(
      title: widget.title,
      textFree: widget.textFree,
      solved: _placed == items.length,
      next: widget.next,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الخانات
          for (var i = 0; i < items.length; i++)
            Container(
              key: Key('order_slot_$i'),
              margin: const EdgeInsets.only(bottom: 10),
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color:
                    i < _placed ? const Color(0xFFDDF2D6) : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: i < _placed
                        ? AppColors.leaf
                        : AppColors.navy.withValues(alpha: 0.25),
                    width: 2),
              ),
              child: Row(children: [
                IconBubble(
                  color: i < _placed ? AppColors.leaf : AppColors.navy,
                  size: 34,
                  child: Text(displayDigits(i + 1),
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: i < _placed
                      ? PopIn(
                          child: Text(items[i],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontFamily: font,
                                  fontSize: size,
                                  height: widget.quran ? 1.9 : 1.2,
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.w700)),
                        )
                      : const SizedBox.shrink(),
                ),
              ]),
            ),
          const SizedBox(height: 14),
          // العناصر المتبقية
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final i in _pool)
                if (i >= _placed)
                  Shake(
                    trigger: _wrong == i ? _wrongTick : 0,
                    child: ConstrainedBox(
                      // الحروف والرموز القصيرة بلاطات صغيرة متجاورة.
                      constraints: items[i].characters.length <= 3
                          ? const BoxConstraints.tightFor(width: 88)
                          : BoxConstraints(
                              minWidth: 90, maxWidth: widget.quran ? 600 : 260),
                      child: _tile(items[i],
                          key: Key('order_item_$i'),
                          color: Colors.white,
                          size: size,
                          font: font,
                          onTap: () => _tap(i)),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── بطاقات الذاكرة

/// بطاقات مقلوبة: يقلب الطفل اثنتين، فإن تطابقتا بقيتا مكشوفتين.
class MemoryStepView extends StatefulWidget {
  const MemoryStepView({
    super.key,
    required this.step,
    required this.onSolved,
    this.next,
    this.textFree = false,
  });

  final LessonStep step;
  final bool textFree;
  final VoidCallback onSolved;
  final Widget? next;

  /// مهلة قبل قلب بطاقتين غير متطابقتين.
  static Duration flipBack = const Duration(milliseconds: 800);

  @override
  State<MemoryStepView> createState() => _MemoryStepViewState();
}

class _MemoryStepViewState extends State<MemoryStepView> {
  late final List<String> _deck = () {
    final c = widget.step.cards;
    final all = [...c, ...c];
    return [for (final i in GameShuffle.order(all.length)) all[i]];
  }();
  final Set<int> _open = {};
  final Set<int> _matched = {};
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _flip(int k) {
    if (_open.length == 2 || _open.contains(k) || _matched.contains(k)) return;
    Sfx.play(SfxSound.tap);
    setState(() => _open.add(k));
    if (_open.length < 2) return;
    final [a, b] = _open.toList();
    if (_deck[a] == _deck[b]) {
      Sfx.play(SfxSound.correct);
      setState(() {
        _matched.addAll(_open);
        _open.clear();
      });
      if (_matched.length == _deck.length) widget.onSolved();
    } else {
      _t = Timer(MemoryStepView.flipBack, () {
        if (mounted) setState(_open.clear);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cols = _deck.length <= 6 ? 3 : 4;
    return _GameFrame(
      title: widget.step.question ?? 'اقلب بطاقتين متشابهتين',
      textFree: widget.textFree,
      solved: _matched.length == _deck.length,
      next: widget.next,
      child: GridView.count(
        crossAxisCount: cols,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          for (var k = 0; k < _deck.length; k++)
            _MemoryCard(
              key: Key('memory_$k'),
              face: _deck[k],
              open: _open.contains(k) || _matched.contains(k),
              matched: _matched.contains(k),
              onTap: () => _flip(k),
            ),
        ],
      ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({
    super.key,
    required this.face,
    required this.open,
    required this.matched,
    required this.onTap,
  });

  final String face;
  final bool open;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: open ? 1 : 0),
        duration: const Duration(milliseconds: 260),
        builder: (_, v, __) {
          final showFace = v >= 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(pi * v),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..rotateY(showFace ? pi : 0),
              child: Tactile(
                color: showFace
                    ? (matched ? const Color(0xFFDDF2D6) : Colors.white)
                    : AppColors.navy,
                radius: 18,
                depth: 5,
                sound: false,
                padding: EdgeInsets.zero,
                border: showFace ? null : AppColors.gold,
                onTap: onTap,
                child: Center(
                  child: showFace
                      ? EmojiOrText(face, size: 40)
                      : const Text('✦',
                          style:
                              TextStyle(fontSize: 30, color: AppColors.gold)),
                ),
              ),
            ),
          );
        },
      );
}

// ───────────────────────────── تتبّع الحرف

/// حرف كبير باهت يمرّ عليه الطفل بإصبعه. نقسم المساحة شبكةً ونعرف الخلايا
/// التي فيها حبر الحرف؛ يُحلّ حين يغطي الطفل أغلبها.
class TraceStepView extends StatefulWidget {
  const TraceStepView({
    super.key,
    required this.step,
    required this.onSolved,
    this.next,
    this.textFree = false,
  });

  final LessonStep step;
  final bool textFree;
  final VoidCallback onSolved;
  final Widget? next;

  /// دقة الشبكة (خلايا في كل ضلع).
  static const grid = 24;

  /// نسبة تغطية الحرف المطلوبة.
  static const needed = 0.85;

  /// للاختبار: خلايا الحبر بدل رسم الحرف فعلًا.
  static Set<int>? maskOverride;

  /// تغطية خلايا الحبر بخلايا اللمس.
  static double coverage(Set<int> ink, Set<int> touched) =>
      ink.isEmpty ? 0 : ink.where(touched.contains).length / ink.length;

  @override
  State<TraceStepView> createState() => _TraceStepViewState();
}

class _TraceStepViewState extends State<TraceStepView> {
  final List<List<Offset>> _strokes = [];
  final Set<int> _touched = {};
  Set<int>? _ink;
  double? _side;
  bool _solved = false;

  String get _letter => widget.step.prompt ?? 'ب';

  /// حرف واحد بحجم كبير، والكلمة تصغر على قد عدد حروفها عشان تدخل في اللوحة.
  double get _scale {
    final n = _letter.runes.where((r) => r < 0x064B || r > 0x0652).length;
    return n <= 1 ? 0.6 : (1.1 / n).clamp(0.25, 0.6);
  }

  Future<void> _buildMask(double side) async {
    if (TraceStepView.maskOverride != null) {
      setState(() => _ink = TraceStepView.maskOverride);
      return;
    }
    const n = TraceStepView.grid;
    // ارسم بحجم الشبكة مباشرة: كل بكسل خلية.
    final small = ui.PictureRecorder();
    Canvas(small)
      ..scale(n / side)
      ..drawImage(await _full(side), Offset.zero, Paint());
    final data = await (await small.endRecording().toImage(n, n))
        .toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null || !mounted) return;
    final ink = <int>{};
    for (var k = 0; k < n * n; k++) {
      if (data.getUint8(k * 4 + 3) > 60) ink.add(k);
    }
    setState(() => _ink = ink);
  }

  Future<ui.Image> _full(double side) {
    final rec = ui.PictureRecorder();
    final tp = _letterPainter(side, Colors.black);
    tp.paint(Canvas(rec), _letterOffset(tp, side));
    return rec.endRecording().toImage(side.ceil(), side.ceil());
  }

  /// يوسّط الحرف رأسيًا في اللوحة.
  static Offset _letterOffset(TextPainter tp, double side) =>
      Offset(0, (side - tp.height) / 2);

  TextPainter _letterPainter(double side, Color color) {
    final tp = TextPainter(
      text: TextSpan(
          text: _letter,
          style: TextStyle(
              fontFamily: 'Baloo',
              fontSize: side * _scale,
              height: 1,
              color: color,
              fontWeight: FontWeight.w800)),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(minWidth: side, maxWidth: side);
    return tp;
  }

  void _add(Offset p) {
    final side = _side;
    if (side == null || _solved) return;
    setState(() {
      _strokes.last.add(p);
      const n = TraceStepView.grid;
      final cell = side / n;
      // فرشاة بعرض خليتين تقريبًا.
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final cx = (p.dx / cell).floor() + dx;
          final cy = (p.dy / cell).floor() + dy;
          if (cx >= 0 && cy >= 0 && cx < n && cy < n) _touched.add(cy * n + cx);
        }
      }
    });
    final ink = _ink;
    if (ink != null &&
        TraceStepView.coverage(ink, _touched) >= TraceStepView.needed) {
      Sfx.play(SfxSound.correct);
      setState(() => _solved = true);
      widget.onSolved();
    }
  }

  void _clear() => setState(() {
        _strokes.clear();
        _touched.clear();
      });

  @override
  Widget build(BuildContext context) {
    return _GameFrame(
      title: widget.step.question ?? 'مرّ بإصبعك على الحرف',
      textFree: widget.textFree,
      solved: _solved,
      next: widget.next,
      child: Column(children: [
        LayoutBuilder(builder: (context, box) {
          final side = min(box.maxWidth, 340.0);
          if (_side != side) {
            _side = side;
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _buildMask(side));
          }
          return Container(
            key: const Key('trace_pad'),
            width: side,
            height: side,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                  color: _solved ? AppColors.leaf : AppColors.gold, width: 3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) {
                  _strokes.add([]);
                  _add(d.localPosition);
                },
                onPanUpdate: (d) => _add(d.localPosition),
                child: CustomPaint(
                  size: Size(side, side),
                  painter: _TracePainter(
                    letter: _letterPainter(
                        side, AppColors.navy.withValues(alpha: 0.13)),
                    strokes: _strokes,
                    color: _solved ? AppColors.leaf : AppColors.terracotta,
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        if (!_solved)
          IconButton.filledTonal(
            key: const Key('trace_clear'),
            iconSize: 32,
            onPressed: _clear,
            icon: const Icon(Icons.refresh_rounded),
          ),
      ]),
    );
  }
}

class _TracePainter extends CustomPainter {
  _TracePainter(
      {required this.letter, required this.strokes, required this.color});

  final TextPainter letter;
  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    letter.paint(canvas, _TraceStepViewState._letterOffset(letter, size.width));
    final p = Paint()
      ..color = color
      ..strokeWidth = size.width / 16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.isEmpty) continue;
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final o in s.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      if (s.length == 1) path.lineTo(s.first.dx + 0.1, s.first.dy);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) => true;
}
