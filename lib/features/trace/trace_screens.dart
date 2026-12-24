import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/entry_card.dart';
import '../../core/widgets/speak_button.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/letter_sounds.dart';
import '../../domain/letter_trace.dart';
import '../../domain/qaida.dart';

/// ألوان الأقلام: لكل حرف لون ثابت.
const _inks = [
  Color(0xFF3B8BDB),
  Color(0xFFE0628A),
  Color(0xFF55AE3F),
  Color(0xFFEE9530),
  Color(0xFF8662CF),
  Color(0xFF14A08F),
];

/// ألوان بلاطات الحروف الفاتحة.
const _tiles = [
  Color(0xFFE3F0FC),
  Color(0xFFFCE4EC),
  Color(0xFFE3F5DC),
  Color(0xFFFFF0D9),
  Color(0xFFEDE6FA),
  Color(0xFFDDF4F0),
];

Color inkFor(int i) => _inks[i % _inks.length];

/// شكل الحرف ورسمه على الشبكة: يُرسم بالخط مرة صغيرة لقراءة حدوده،
/// ثم يُكبَّر ليملأ اللوحة ويُقرأ رسمه خلايا.
class GlyphShape {
  GlyphShape._(this.letter, this._at, this._center, this._scale, this.grid);

  /// شكل تجريبي بشبكة جاهزة (للاختبارات).
  factory GlyphShape.withGrid(String letter, TraceGrid grid) => GlyphShape._(
      letter, Offset.zero, const Offset(_ref / 2, _ref / 2), 1 / _ref, grid);

  static const n = 72;
  static const _ref = 256.0;
  static const _margin = 0.14;

  final String letter;
  final Offset _at;
  final Offset _center;
  final double _scale;
  final TraceGrid grid;
  final _painters = <int, TextPainter>{};

  static TextPainter _painter(String letter, Paint p) => TextPainter(
        text: TextSpan(
          text: letter,
          style: TextStyle(
            fontFamily: 'Baloo',
            fontWeight: FontWeight.w800,
            fontSize: _ref * 0.6,
            foreground: p,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();

  static void _toUnit(Canvas c, Offset center, double scale) {
    c.translate(0.5, 0.5);
    c.scale(scale);
    c.translate(-center.dx, -center.dy);
  }

  static Future<Uint8List> _alpha(int size, void Function(Canvas) draw) async {
    final rec = ui.PictureRecorder();
    draw(Canvas(rec));
    final pic = rec.endRecording();
    final img = await pic.toImage(size, size);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    pic.dispose();
    final b = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    return Uint8List.fromList([for (var k = 3; k < b.length; k += 4) b[k]]);
  }

  static Future<GlyphShape> build(String letter) async {
    final tp = _painter(letter, Paint()..color = const Color(0xFF000000));
    final at = Offset((_ref - tp.width) / 2, (_ref - tp.height) / 2);
    final r = _ref.toInt();
    final big = await _alpha(r, (c) => tp.paint(c, at));
    var x0 = r, y0 = r, x1 = -1, y1 = -1;
    for (var j = 0; j < r; j++) {
      for (var i = 0; i < r; i++) {
        if (big[j * r + i] < 64) continue;
        x0 = min(x0, i);
        x1 = max(x1, i);
        y0 = min(y0, j);
        y1 = max(y1, j);
      }
    }
    final box = x1 < 0
        ? Rect.fromLTWH(at.dx, at.dy, tp.width, tp.height)
        : Rect.fromLTRB(x0.toDouble(), y0.toDouble(), x1 + 1.0, y1 + 1.0);
    final scale = (1 - 2 * _margin) / max(box.width, box.height);
    final center = box.center;
    final small = await _alpha(n, (c) {
      c.scale(n.toDouble());
      _toUnit(c, center, scale);
      tp.paint(c, at);
    });
    return GlyphShape._(letter, at, center, scale,
        TraceGrid(n, [for (final a in small) a > 100]));
  }

  /// يرسم الحرف في لوحة ضلعها [side]. [slot] يميّز الأقلام المحفوظة.
  void paint(Canvas c, double side, int slot, Paint Function() paint) {
    final tp = _painters[slot] ??= _painter(letter, paint());
    c.save();
    c.scale(side);
    _toUnit(c, _center, _scale);
    tp.paint(c, _at);
    c.restore();
  }
}

/// شكل كل حرف يُحسب مرة ويبقى.
final glyphShapeProvider = FutureProvider.family<GlyphShape, String>(
    (ref, letter) => GlyphShape.build(letter));

/// يقرأ ويحفظ دفتر الحروف للطفل (على الجهاز فقط).
mixin _TraceStore<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  TraceBook? book;
  int? _loadedFor;

  void loadBookFor(int? childId) {
    if (childId == null || childId == _loadedFor) return;
    _loadedFor = childId;
    ref
        .read(settingsRepositoryProvider)
        .read(TraceBook.key(childId))
        .then(TraceBook.decode)
        .catchError((Object _) => const TraceBook())
        .then((b) {
      if (mounted && _loadedFor == childId) setState(() => book = b);
    });
  }

  void saveBook(int childId, TraceBook b) {
    setState(() => book = b);
    ref
        .read(settingsRepositoryProvider)
        .write(TraceBook.key(childId), b.encode())
        .catchError((Object _) {});
  }
}

/// مدخل «اكتب الحروف» في قسم العربية.
class TraceEntryTile extends StatelessWidget {
  const TraceEntryTile({super.key, this.compact = false});

  /// بطاقة صغيرة في صف المداخل (قسم العربية للأطفال والناشئة).
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? EntryCard(
          tapKey: const Key('open_trace'),
          color: const Color(0xFF3B8BDB),
          emoji: '✍️',
          first: 'أكتب',
          second: 'الحروف',
          onTap: () => context.push('/trace'),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Tactile(
            tapKey: const Key('open_trace'),
            color: const Color(0xFF3B8BDB),
            onTap: () => context.push('/trace'),
            child: const Row(
              children: [
                EmojiOrText('✍️', size: 34),
                SizedBox(width: 12),
                Expanded(
                  child: Text('أكتب الحروف بإصبعي',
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

/// «اكتب الحروف»: الحروف الثمانية والعشرون، وعلى كل حرف نجومه.
class TraceLettersScreen extends ConsumerStatefulWidget {
  const TraceLettersScreen({super.key});

  @override
  ConsumerState<TraceLettersScreen> createState() => _LettersState();
}

class _LettersState extends ConsumerState<TraceLettersScreen> with _TraceStore {
  Future<void> _open(int i, int childId) async {
    Sfx.play(SfxSound.tap);
    await context.push('/trace/$i');
    // نعيد القراءة لتظهر النجوم الجديدة.
    _loadedFor = null;
    if (mounted) loadBookFor(childId);
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    loadBookFor(child?.id);
    final textFree = child?.band() == AgeBand.buraem;
    final b = book ?? const TraceBook();
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : const Text('اكتب الحروف'),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: _Header(done: b.done, textFree: textFree),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24)
                .clearOfSystemBar(context),
            sliver: SliverGrid.count(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.82,
              children: [
                for (var i = 0; i < arabicLetters.length; i++)
                  _LetterTile(
                    index: i,
                    stars: b.starsOf(arabicLetters[i]),
                    onTap: child == null ? null : () => _open(i, child.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.done, required this.textFree});

  final int done;
  final bool textFree;

  @override
  Widget build(BuildContext context) {
    final total = arabicLetters.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF4FA3EE), Color(0xFF3B6FD0)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF3B6FD0).withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 5)),
        ],
      ),
      child: Row(
        children: [
          const Mascot(size: 70, pose: MascotPose.point),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!textFree)
                  const Text('امشِ بإصبعك على الحرف',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: GlossyBar(
                          value: total == 0 ? 0 : done / total,
                          color: AppColors.gold),
                    ),
                    const SizedBox(width: 8),
                    Text('${displayDigits(done)}/${displayDigits(total)}',
                        key: const Key('trace_progress'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile(
      {required this.index, required this.stars, required this.onTap});

  final int index;
  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final letter = arabicLetters[index];
    return Semantics(
      label: 'حرف ال${arabicLetterNames[index]}',
      value: stars == 0
          ? 'لم يُكتب بعد'
          : '${displayDigits(stars)} من ${displayDigits(3)} نجوم',
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Tactile(
        tapKey: Key('trace_letter_$index'),
        color: stars > 0 ? Colors.white : _tiles[index % _tiles.length],
        border: stars > 0 ? inkFor(index) : null,
        gradient: false,
        radius: 20,
        depth: 5,
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
        onTap: onTap,
        child: Column(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(letter,
                    style: TextStyle(
                        color: stars > 0 ? inkFor(index) : AppColors.navy,
                        fontSize: 44,
                        fontWeight: FontWeight.w800)),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 1; s <= 3; s++)
                  s <= stars
                      ? const Icon3D('star', size: 15)
                      : Icon(Icons.star_rounded,
                          size: 15,
                          color: AppColors.navy.withValues(alpha: 0.15)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// لوحة الكتابة: الحرف باهت، والطفل يمشي عليه بإصبعه.
class TraceLetterScreen extends ConsumerStatefulWidget {
  const TraceLetterScreen({super.key, required this.index});

  final int index;

  @override
  ConsumerState<TraceLetterScreen> createState() => _TraceLetterState();
}

class _TraceLetterState extends ConsumerState<TraceLetterScreen>
    with _TraceStore {
  late int _i = widget.index.clamp(0, arabicLetters.length - 1);
  final _strokes = <List<Offset>>[];
  TraceAttempt? _attempt;
  int? _pointer;
  int _rev = 0;

  /// نجوم هذه المحاولة بعد النجاح (صفر قبله).
  int _stars = 0;

  /// الحرف الذي نُطق: يُسمع صوت الحرف مرة حين يظهر.
  int? _spoken;
  LessonAudio? _audio;

  String get _letter => arabicLetters[_i];

  @override
  void dispose() {
    _audio?.stop();
    super.dispose();
  }

  /// صوت الحرف: «بَطَّةٌ... بَ، بَ، بَ».
  void _say() {
    final clip = letterSoundClip(_letter);
    if (clip == null) return;
    final audio = _audio ?? ref.read<LessonAudio>(lessonAudioProvider);
    _audio = audio;
    audio.playAsset(clip);
  }

  void _sayOnce() {
    if (_spoken == _i) return;
    _spoken = _i;
    final i = _i;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _i == i) _say();
    });
  }

  /// أقصى مسافة بين نقطتين في الأثر، حتى لا تفوت الحركةُ السريعة خلايا.
  static const _step = 0.012;

  void _down(PointerDownEvent e, double side, GlyphShape shape) {
    if (_stars > 0 || _pointer != null) return;
    _pointer = e.pointer;
    final a = _attempt ??= TraceAttempt(shape.grid);
    final u = e.localPosition / side;
    _strokes.add([u]);
    a.add(u.dx, u.dy);
    setState(() => _rev++);
  }

  void _move(PointerMoveEvent e, double side) {
    if (e.pointer != _pointer || _strokes.isEmpty) return;
    final a = _attempt!;
    final u = e.localPosition / side;
    final last = _strokes.last.last;
    final steps = ((u - last).distance / _step).ceil();
    for (var k = 1; k <= steps; k++) {
      final p = Offset.lerp(last, u, k / steps)!;
      a.add(p.dx, p.dy);
    }
    _strokes.last.add(u);
    setState(() => _rev++);
  }

  void _up(PointerEvent e, int? childId) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final a = _attempt;
    if (a == null || _stars > 0 || !a.passed) return;
    _stars = a.stars;
    Sfx.play(SfxSound.cheer);
    if (childId != null) {
      saveBook(childId, (book ?? const TraceBook()).record(_letter, _stars));
    } else {
      setState(() {});
    }
  }

  void _clear() {
    Sfx.play(SfxSound.tap);
    setState(() {
      _strokes.clear();
      _attempt = null;
      _pointer = null;
      _stars = 0;
      _rev++;
    });
  }

  void _go(int i) {
    if (i < 0 || i >= arabicLetters.length) {
      context.pop();
      return;
    }
    Sfx.play(SfxSound.step);
    setState(() {
      _i = i;
      _strokes.clear();
      _attempt = null;
      _pointer = null;
      _stars = 0;
      _rev++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    loadBookFor(child?.id);
    final textFree = child?.band() == AgeBand.buraem;
    final shape = ref.watch(glyphShapeProvider(_letter)).valueOrNull;
    final ink = inkFor(_i);
    final a = _attempt;
    final progress = a == null
        ? 0.0
        : (a.coverage / TraceAttempt.passCoverage).clamp(0.0, 1.0);
    final best = (book ?? const TraceBook()).starsOf(_letter);
    _sayOnce();
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : Text('اكتب حرف ال${arabicLetterNames[_i]}'),
      ),
      body: ConfettiBurst(
        key: ValueKey('trace_confetti_${_i}_$_stars'),
        play: _stars > 0,
        child: SafeArea(
          top: false,
          child: LayoutBuilder(builder: (context, box) {
            // اللوحة مربعة بأكبر حجم يترك مكانًا للأزرار تحتها، ولجملة
            // الفانوس التي تطول سطرًا مع الخط الكبير.
            final grow = MediaQuery.textScalerOf(context).scale(100) / 100 - 1;
            final reserve = 270 + 80 * grow.clamp(0.0, 1.0);
            final side = min(box.maxWidth - 32, box.maxHeight - reserve)
                .clamp(160.0, 560.0);
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Hint(done: _stars > 0, textFree: textFree, onSpeak: _say),
                const SizedBox(height: 8),
                Center(
                  child: _Paper(
                    side: side,
                    child: shape == null
                        ? const Center(child: CircularProgressIndicator())
                        : Listener(
                            key: const Key('trace_canvas'),
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (e) => _down(e, side, shape),
                            onPointerMove: (e) => _move(e, side),
                            onPointerUp: (e) => _up(e, child?.id),
                            onPointerCancel: (e) => _up(e, child?.id),
                            child: Stack(
                              children: [
                                RepaintBoundary(
                                  child: CustomPaint(
                                    size: Size.square(side),
                                    painter: _GlyphPainter(shape),
                                  ),
                                ),
                                CustomPaint(
                                  size: Size.square(side),
                                  painter: _InkPainter(
                                    shape: shape,
                                    strokes: _strokes,
                                    ink: ink,
                                    done: _stars > 0,
                                    rev: _rev,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _stars > 0
                      ? _DonePanel(
                          stars: _stars,
                          textFree: textFree,
                          last: _i == arabicLetters.length - 1,
                          onNext: () => _go(_i + 1),
                          onAgain: _clear,
                        )
                      : _Controls(
                          progress: progress,
                          best: best,
                          ink: ink,
                          canPrev: _i > 0,
                          canNext: _i < arabicLetters.length - 1,
                          onPrev: () => _go(_i - 1),
                          onNext: () => _go(_i + 1),
                          onClear: _strokes.isEmpty ? null : _clear,
                        ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// ورقة الكتابة: بيضاء بسطرين منقّطين كدفتر المدرسة.
class _Paper extends StatelessWidget {
  const _Paper({required this.side, required this.child});

  final double side;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: side,
        height: side,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFFEFE4CC), width: 2),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 6)),
          ],
        ),
        child: child,
      );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.shape);

  final GlyphShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final guide = Paint()
      ..color = const Color(0xFFE9DDC2)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final y in [0.2, 0.8]) {
      for (var x = 0.06; x < 0.94; x += 0.04) {
        canvas.drawLine(
            Offset(x * s, y * s), Offset((x + 0.015) * s, y * s), guide);
      }
    }
    shape.paint(canvas, s, 0, () => Paint()..color = const Color(0xFFF3EAD6));
    shape.paint(
        canvas,
        s,
        1,
        () => Paint()
          ..color = const Color(0xFFD8C298)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.shape != shape;
}

class _InkPainter extends CustomPainter {
  _InkPainter({
    required this.shape,
    required this.strokes,
    required this.ink,
    required this.done,
    required this.rev,
  });

  final GlyphShape shape;
  final List<List<Offset>> strokes;
  final Color ink;
  final bool done;
  final int rev;

  /// عرض القلم من ضلع اللوحة.
  static const width = 0.07;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final pen = Paint()
      ..color = ink.withValues(alpha: done ? 0.3 : 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dot = Paint()..color = pen.color;
    for (final st in strokes) {
      if (st.length == 1) {
        canvas.drawCircle(st.first * s, width * s / 2, dot);
        continue;
      }
      final path = Path()..moveTo(st.first.dx * s, st.first.dy * s);
      for (final p in st.skip(1)) {
        path.lineTo(p.dx * s, p.dy * s);
      }
      canvas.drawPath(path, pen);
    }
    // بعد النجاح يمتلئ الحرف بلون القلم.
    if (done) shape.paint(canvas, s, 2, () => Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_InkPainter old) =>
      old.rev != rev || old.done != done || old.shape != shape;
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.progress,
    required this.best,
    required this.ink,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onClear,
  });

  final double progress;
  final int best;
  final Color ink;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            children: [
              Expanded(
                child: GlossyBar(
                    value: progress,
                    color: ink,
                    track: const Color(0xFFEBDDBE)),
              ),
              const SizedBox(width: 10),
              for (var s = 1; s <= 3; s++)
                s <= best
                    ? const Icon3D('star', size: 20)
                    : Icon(Icons.star_rounded,
                        size: 20,
                        color: AppColors.navy.withValues(alpha: 0.15)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _RoundButton(
                key: const Key('trace_prev'),
                icon: Icons.arrow_back_rounded,
                label: 'الحرف السابق',
                color: AppColors.gold,
                onTap: canPrev ? onPrev : null,
              ),
              _RoundButton(
                key: const Key('trace_clear'),
                icon: Icons.refresh_rounded,
                label: 'امسح',
                color: const Color(0xFFE0628A),
                onTap: onClear,
              ),
              _RoundButton(
                key: const Key('trace_next'),
                icon: Icons.arrow_forward_rounded,
                label: 'الحرف التالي',
                color: AppColors.gold,
                onTap: canNext ? onNext : null,
              ),
            ],
          ),
        ],
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        enabled: onTap != null,
        excludeSemantics: true,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.35 : 1,
          child: Tactile(
            color: color,
            radius: 40,
            depth: 6,
            padding: const EdgeInsets.all(14),
            onTap: onTap,
            child: Icon(icon, color: Colors.white, size: 34),
          ),
        ),
      );
}

/// الفانوس يشرح ثم يفرح: «امشِ بإصبعك على الحرف» ثم «أحسنت!».
class _Hint extends StatelessWidget {
  const _Hint({
    required this.done,
    required this.textFree,
    required this.onSpeak,
  });

  final bool done;
  final bool textFree;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Mascot(
                key: ValueKey(done),
                size: 64,
                pose: done ? MascotPose.cheer : MascotPose.point),
            if (!textFree) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: done ? const Color(0xFFE3F6DC) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: done ? AppColors.leaf : const Color(0xFFEFE4CC),
                        width: 2),
                  ),
                  child: Text(done ? 'أحسنت!' : 'امشِ بإصبعك على الحرف',
                      style: TextStyle(
                          color:
                              done ? const Color(0xFF2E7D32) : AppColors.navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ],
            const SizedBox(width: 10),
            SpeakButton(
                key: const Key('trace_speak'),
                onTap: onSpeak,
                size: textFree ? 30 : 26),
          ],
        ),
      );
}

class _DonePanel extends StatelessWidget {
  const _DonePanel({
    required this.stars,
    required this.textFree,
    required this.last,
    required this.onNext,
    required this.onAgain,
  });

  final int stars;
  final bool textFree;
  final bool last;
  final VoidCallback onNext;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('trace_done'),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F6DC),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.leaf, width: 2),
        ),
        child: Row(
          children: [
            const SizedBox(width: 4),
            Expanded(
              child: Row(
                children: [
                  for (var s = 1; s <= 3; s++)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: s <= stars
                          ? PopIn(
                              delayMs: 120 * s,
                              child: const Icon3D('star', size: 40))
                          : Icon(Icons.star_rounded,
                              size: 40,
                              color: AppColors.navy.withValues(alpha: 0.15)),
                    ),
                ],
              ),
            ),
            if (stars < 3)
              _RoundButton(
                key: const Key('trace_again'),
                icon: Icons.refresh_rounded,
                label: 'مرة أخرى',
                color: const Color(0xFFE0628A),
                onTap: onAgain,
              ),
            const SizedBox(width: 8),
            _RoundButton(
              key: const Key('trace_next_done'),
              icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
              label: last ? 'انتهيت' : 'الحرف التالي',
              color: AppColors.leaf,
              onTap: onNext,
            ),
          ],
        ),
      );
}
