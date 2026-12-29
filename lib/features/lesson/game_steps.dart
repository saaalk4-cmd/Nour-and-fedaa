import '../../core/widgets/emoji3d.dart';
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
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
    required this.board,
    this.picture,
    this.next,
  });

  final String? title;

  /// رمز كبير فوق السؤال (الصورة التي يكتب الطفل اسمها).
  final String? picture;
  final bool textFree;
  final bool solved;

  /// ساحة اللعب، ومعها العرض والارتفاع الباقيان لها على الشاشة قبل التمرير.
  final Widget Function(BuildContext context, Size room) board;
  final Widget? next;

  static const _titleStyle = TextStyle(
      color: AppColors.navy, fontSize: 24, fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context) => SafeArea(
        child: LayoutBuilder(builder: (context, area) {
          final title = textFree ? null : this.title;
          final small = area.maxHeight < 560;
          final pad = small ? 10.0 : 16.0;
          final width = area.maxWidth - 40;
          final art = small ? 52.0 : 84.0;
          final head = (picture == null ? 0.0 : art * 1.3 + pad / 2) +
              (title == null
                  ? 0.0
                  : textHeight(context, title, _titleStyle, width) + pad);
          return Column(
            children: [
              Expanded(
                child: MoreBelow(
                  show: !solved,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20, pad, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (picture case final p?) ...[
                          Center(
                              child: EmojiOrText(p,
                                  key: const Key('game_picture'), size: art)),
                          SizedBox(height: pad / 2),
                        ],
                        if (title != null) ...[
                          Text(title,
                              textAlign: TextAlign.center, style: _titleStyle),
                          SizedBox(height: pad),
                        ],
                        board(context,
                            Size(width, area.maxHeight - head - pad - 16)),
                      ],
                    ),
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
                      if (textFree)
                        const EmojiOrText('⭐', size: 28)
                      else
                        // في فقاعة كأن الفانوس يقولها: تُقرأ فوق أي رسمة.
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                  color: AppColors.navy.withValues(alpha: 0.12),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4)),
                            ],
                          ),
                          child: const Text('أحسنت!',
                              style: TextStyle(
                                  color: AppColors.leaf,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800)),
                        ),
                    ],
                  ),
                ),
              // قبل الحل تأخذ الساحة الشاشة كلها، فلا يُحجز مكان زر لم يظهر.
              if (next != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                  child: SizedBox(height: 72, child: next),
                ),
            ],
          );
        }),
      );
}

/// كلام البلاطة. [font]: لنص المصحف.
TextStyle _tileWords(double size, [String? font]) => TextStyle(
    fontFamily: font,
    fontSize: size,
    height: font == null ? 1.2 : 1.9,
    color: AppColors.navy,
    fontWeight: FontWeight.w800);

/// ما تأخذه حافة البلاطة وحشوتها من عرضها.
const _tileEdge = 23.0;

/// بلاطة لعب صغيرة: رمز كبير أو كلمة.
Widget _tile(
  String text, {
  required Key key,
  required Color color,
  required VoidCallback? onTap,
  Color? border,
  double size = 34,
  required EdgeInsets padding,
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
      padding: padding + const EdgeInsets.symmetric(horizontal: 10),
      onTap: onTap,
      child: Center(
        child: EmojiOrText(text, size: size, style: _tileWords(size, font)),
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
      board: (context, room) {
        final tight = room.height < pairs.length * 100;
        final gap = tight ? 8.0 : 12.0;
        final pad = EdgeInsets.symmetric(vertical: tight ? 8 : 12);
        const between = 18.0;
        final shrink = _shrink(context, (room.width - between) / 2 - _tileEdge);
        double sizeOf(String s) => _size(s) * (isEmoji(s) ? 1 : shrink);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(children: [
                for (var i = 0; i < pairs.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: gap),
                    child: _tile(
                      pairs[i].$1,
                      key: Key('match_a_$i'),
                      color: colorFor(i, left: true),
                      border: _picked == i ? AppColors.gold : null,
                      size: sizeOf(pairs[i].$1),
                      padding: pad,
                      onTap: () => _pickLeft(i),
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: between),
            Expanded(
              child: Column(children: [
                for (final j in _rightOrder)
                  Padding(
                    padding: EdgeInsets.only(bottom: gap),
                    child: Shake(
                      trigger: _wrongRight == j ? _wrongTick : 0,
                      child: _tile(
                        pairs[j].$2,
                        key: Key('match_b_$j'),
                        color: colorFor(j, left: false),
                        size: sizeOf(pairs[j].$2),
                        padding: pad,
                        onTap: () => _pickRight(j),
                      ),
                    ),
                  ),
              ]),
            ),
          ],
        );
      },
    );
  }

  /// الرمز والحرف كبيران، والكلمة أصغر، والعبارة بمقاس يتسع لها نصف الشاشة.
  static double _size(String s) => switch (s.characters.length) {
        <= 3 => 34,
        <= 8 => 28,
        _ => 22,
      };

  /// ما يصغر به الكلام كله معًا إن كان عرض البلاطة [room] أضيق من أطول كلمة
  /// (مع الخط الكبير)، فلا تنكسر.
  double _shrink(BuildContext context, double room) => [
        for (final (a, b) in widget.step.pairs)
          for (final s in [a, b])
            if (!isEmoji(s))
              sizeToFit(context, s.split(' '), _tileWords(_size(s)), room) /
                  _size(s),
      ].fold(1, min);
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
        picture: step.prompt,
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
    this.picture,
    this.quran = false,
    this.next,
  });

  final List<String> items;

  /// صورة ما يرتّبه الطفل كله، فوق السؤال.
  final String? picture;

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

  /// عناصر الكلام المتبقية، لتبقى ظاهرة كلما نزلت من تحت الخانات التي تمتلئ.
  /// (والبطاقات المصوّرة لا يتغيّر مكانها.)
  final _left = GlobalKey();

  void _tap(int i) {
    if (i < _placed) return;
    if (i == _placed) {
      Sfx.play(SfxSound.correct);
      setState(() => _placed++);
      if (_placed == widget.items.length) {
        widget.onSolved();
      } else if (_left.currentContext case final left?) {
        keepOnScreen(left);
      }
    } else {
      Sfx.play(SfxSound.wrong);
      setState(() {
        _wrongTick++;
        _wrong = i;
      });
    }
  }

  static const _name = TextStyle(
      color: AppColors.navy,
      fontSize: 15,
      height: 1.15,
      fontWeight: FontWeight.w800);

  /// ما يأخذه إطار البطاقة وحافتها من ارتفاعها. ومن عرضها 16.
  static const _edge = 20.0;

  /// وجه بطاقة الصورة: الصورة كبيرة، واسمها تحتها (من غير كلام للصغار). [share]:
  /// ما تأخذه الصورة من الارتفاع، وما يأخذه الاسم.
  Widget _face(int i, TextStyle name, (int, int) share) => Padding(
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          Expanded(
            flex: share.$1,
            child: FittedBox(child: EmojiOrText(widget.pictures[i], size: 48)),
          ),
          if (!widget.textFree)
            Expanded(
              flex: share.$2,
              child: Center(
                child: Text(widget.items[i],
                    textAlign: TextAlign.center, style: name),
              ),
            ),
        ]),
      );

  /// لعبة الصور: خانات مرقّمة فوق، والبطاقات المخلوطة تحت. مكان البطاقة اللي
  /// اتحطت بيفضل فاضي، فالباقي ما يتحركش من تحت صباع الطفل.
  Widget _pictureBoard(BuildContext context, Size room) {
    final items = widget.items;
    final ratio = widget.textFree ? 1.0 : 1.2;
    // صفوف الخانات وصفوف البطاقات معًا على الشاشة، ما بقيت البطاقة سهلة اللمس.
    final rows = 2 * (items.length / 3).ceil();
    final fits = ((room.height - 18) / rows - 10) / ratio;
    // تلات بطاقات في السطر دايمًا، حتى على التابلت، فالسطور متوازنة.
    final w = min(min(150.0, (room.width - 20) / 3), max(84.0, fits));
    final h = w * ratio;
    bool whole(String name) =>
        widestWord(context, [name], _name) <= w - 16 &&
        textHeight(context, name, _name, w - 16) <= (h - _edge) * 4 / 9;
    if (!widget.textFree && !items.every(whole))
      return _wordyBoard(context, room);
    return _board(
      width: 3 * w + 20,
      slots: [
        for (var i = 0; i < items.length; i++)
          _pictureSlot(i, Size(w, h), _name, (5, 4)),
      ],
      card: Size(w, h),
      name: _name,
      share: (5, 4),
    );
  }

  /// على الهاتف الصغير، أو بخط كبير، لا تسع البطاقة اسمها: فالخانات صف واحد من
  /// الصور، والبطاقات تأخذ بقية الشاشة وتتسع لأسمائها. وفي الآخر تظهر الخطوات كلها
  /// بأسمائها مرتّبة.
  Widget _wordyBoard(BuildContext context, Size room) {
    final items = widget.items, n = items.length;
    final words = [for (final name in items) ...name.split(' ')];
    final per =
        roomFor(context, words, _name, (room.width - 20) / 3 - 16) >= nearFull
            ? 3
            : 2;
    final w = min(190.0, (room.width - 10 * (per - 1)) / per);
    final name =
        _name.copyWith(fontSize: sizeToFit(context, words, _name, w - 16));
    final lines = [
      for (final s in items) textHeight(context, s, name, w - 16),
    ].reduce(max).ceil();
    final slot = min(48.0, (room.width - 6 * (n - 1)) / n);
    final rows = (n / per).ceil();
    final free = (room.height - slot - 18 + 10) / rows - 10 - _edge - lines;
    final share = (free.clamp(w * 0.42, w * 0.7).round(), lines);
    final card = Size(w, _edge + share.$1 + share.$2);
    final solved = _placed == n;
    return _board(
      width: per * w + 10 * (per - 1),
      slots: [
        for (var i = 0; i < n; i++)
          solved
              ? _pictureSlot(i, card, name, share)
              : _pictureSlot(i, Size.square(slot), null, (1, 0)),
      ],
      space: solved ? 10 : 6,
      card: solved ? null : card,
      name: name,
      share: share,
    );
  }

  /// خانة لما يأتي في موضع [i]: رقمها، ثم ما وُضع فيها. و[name] إن كان لاسمه مكان.
  Widget _pictureSlot(int i, Size size, TextStyle? name, (int, int) share) {
    final done = i < _placed;
    return Container(
      key: Key('order_slot_$i'),
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: done
            ? const Color(0xFFDDF2D6)
            : AppColors.navy.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(name == null ? 14 : 20),
        border: Border.all(
            color:
                done ? AppColors.leaf : AppColors.navy.withValues(alpha: 0.25),
            width: 2),
      ),
      child: !done
          ? Center(
              child: FittedBox(
                child: Text(displayDigits(i + 1),
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.55),
                        fontSize: size.width * 0.4,
                        fontWeight: FontWeight.w900)),
              ),
            )
          : name == null
              ? PopIn(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: FittedBox(
                      child: Semantics(
                        label: widget.items[i],
                        excludeSemantics: true,
                        child: EmojiOrText(widget.pictures[i], size: 48),
                      ),
                    ),
                  ),
                )
              : Stack(children: [
                  Positioned.fill(child: PopIn(child: _face(i, name, share))),
                  PositionedDirectional(
                    top: 4,
                    start: 4,
                    child: IconBubble(
                      color: AppColors.leaf,
                      size: 26,
                      shine: 0,
                      child: Text(displayDigits(i + 1),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]),
    );
  }

  /// الخانات [slots] فوق، وتحتها البطاقات المخلوطة بمقاس [card] (أو لا شيء بعد
  /// أن رُتّبت كلها).
  Widget _board({
    required double width,
    required List<Widget> slots,
    required Size? card,
    required TextStyle name,
    required (int, int) share,
    double space = 10,
  }) =>
      Center(
          child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: space,
              runSpacing: space,
              children: slots,
            ),
            const SizedBox(height: 18),
            if (card case Size(width: final w, height: final h))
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
                                    child: _face(i, name, share)),
                              ),
                            ),
                    ),
                ],
              ),
          ],
        ),
      ));

  @override
  Widget build(BuildContext context) => _GameFrame(
        title: widget.title,
        picture: widget.picture,
        textFree: widget.textFree,
        solved: _placed == widget.items.length,
        next: widget.next,
        board: (context, room) => widget.pictures.isNotEmpty
            ? _pictureBoard(context, room)
            : _textBoard(context, room),
      );

  TextStyle _style(double size) =>
      _tileWords(size, widget.quran ? 'AmiriQuran' : null);

  /// أوسع عرض لبطاقة العنصر الطويل، والحروف والرموز القصيرة بلاطات متجاورة.
  double get _widest => widget.quran ? 600 : 260;
  static bool _short(String s) => s.characters.length <= 3;

  /// عرض البلاطات القصيرة كلها: ما يسع أوسعها.
  double _narrow(BuildContext context, TextStyle style) {
    final short = widget.items.where(_short);
    if (short.isEmpty) return 88;
    return max(88, widestWord(context, short, style) + _tileEdge + 1);
  }

  /// الحشوة فوق [item] وتحته: [pad]، أو أكثر ليبقى التشكيل داخل البطاقة. وكلمات
  /// الجملة متجاورة، فحشوتها واحدة.
  EdgeInsets _room(
          BuildContext context, String item, TextStyle style, double pad) =>
      roomForMarks(context, widget.quran ? [item] : widget.items, style, pad);

  /// ارتفاع خانة [item] وفيها سطر واحد: كما هي قبل أن تمتلئ، فلا يتحرك ما تحتها.
  double _slotHeight(BuildContext context, String item, TextStyle style,
          {required bool roomy}) =>
      max(
          roomy ? 56.0 : 46.0,
          textHeight(context, 'ا', style, double.infinity) +
              _room(context, item, style, _slotPad(roomy)).vertical +
              2 * _slotBorder);
  static double _slotPad(bool roomy) => roomy ? 8 : 3;
  static const _slotBorder = 2.0;

  /// ارتفاع العناصر كلها تحت الخانات في أول اللعبة.
  double _poolHeight(BuildContext context, double width, TextStyle style,
      {required double pad, required double space}) {
    final around = 8 + space; // إطار البطاقة وحافتها، والمسافة بعدها
    var h = 0.0;
    var short = 0;
    var tallest = 0.0;
    for (final s in widget.items) {
      final high = _room(context, s, style, pad).vertical + around;
      if (_short(s)) {
        short++;
        tallest = max(tallest, style.fontSize! * 1.3 + high);
      } else {
        h += textHeight(context, s, style, min(width, _widest) - _tileEdge) +
            high;
      }
    }
    final perRow = max(1, (width + 10) ~/ (_narrow(context, style) + 10));
    return h + (short / perRow).ceil() * tallest;
  }

  /// خانات مرقّمة فوق، والعناصر المخلوطة تحت. وإن لم تتسع الشاشة لها كلها تظهر
  /// الخانة الجارية وحدها والباقية أرقام صغيرة، فتبقى العناصر أمام الطفل.
  Widget _textBoard(BuildContext context, Size room) {
    final items = widget.items;
    final big = !widget.quran && _short(items.first);
    bool fits(double top, double size, double pad, double space) =>
        top +
            _poolHeight(context, room.width, _style(size),
                pad: pad, space: space) <=
        room.height;
    final large = _style(big ? 34 : 22);
    final slots = [
      for (final s in items) _slotHeight(context, s, large, roomy: true) + 10,
    ].fold(14.0, (sum, h) => sum + h);
    final roomy = fits(slots, large.fontSize!, 12, 10);
    final style = roomy ? large : _style(big ? 34 : 20);
    // الخانة الجارية، وتحتها صف الأرقام وما حوله.
    final slot = _slotHeight(context, items.first, style, roomy: false) + 44;
    final (pad, space) = roomy
        ? (12.0, 10.0)
        : fits(slot, style.fontSize!, 6, 10)
            ? (6.0, 10.0)
            : (4.0, 7.0);
    final waiting = roomy ? items.length : min(_placed + 1, items.length);
    final narrow = _narrow(context, style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // الخانات
        for (var i = 0; i < waiting; i++)
          _slot(context, i, style, roomy: roomy),
        if (waiting < items.length)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                for (var i = waiting; i < items.length; i++)
                  Opacity(
                    key: Key('order_slot_$i'),
                    opacity: 0.55,
                    child: _number(i, AppColors.navy, 26),
                  ),
              ],
            ),
          ),
        SizedBox(height: roomy ? 14 : 10),
        // العناصر المتبقية
        Wrap(
          key: _left,
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: space,
          children: [
            for (final i in _pool)
              if (i >= _placed)
                Shake(
                  trigger: _wrong == i ? _wrongTick : 0,
                  child: ConstrainedBox(
                    constraints: _short(items[i])
                        ? BoxConstraints.tightFor(width: narrow)
                        : BoxConstraints(minWidth: 90, maxWidth: _widest),
                    child: _tile(items[i],
                        key: Key('order_item_$i'),
                        color: Colors.white,
                        size: style.fontSize!,
                        font: style.fontFamily,
                        padding: _room(context, items[i], style, pad),
                        onTap: () => _tap(i)),
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Widget _number(int i, Color color, double size) => IconBubble(
        color: color,
        size: size,
        shine: 0,
        child: Text(displayDigits(i + 1),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800)),
      );

  /// خانة بعرض الشاشة: خضراء بعد أن تمتلئ، وذهبية حين يأتي دورها.
  Widget _slot(BuildContext context, int i, TextStyle style,
      {required bool roomy}) {
    final done = i < _placed;
    return Container(
      key: Key('order_slot_$i'),
      margin: EdgeInsets.only(bottom: roomy ? 10 : 6),
      constraints: BoxConstraints(
          minHeight:
              _slotHeight(context, widget.items[i], style, roomy: roomy)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: done
            ? const Color(0xFFDDF2D6)
            : Colors.white.withValues(alpha: i == _placed ? 0.6 : 0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: done
                ? AppColors.leaf
                : i == _placed
                    ? AppColors.gold
                    : AppColors.navy.withValues(alpha: 0.25),
            width: _slotBorder),
      ),
      child: Row(children: [
        _number(i, done ? AppColors.leaf : AppColors.navy, roomy ? 34 : 30),
        const SizedBox(width: 10),
        Expanded(
          child: done
              ? PopIn(
                  child: Padding(
                    padding:
                        _room(context, widget.items[i], style, _slotPad(roomy)),
                    child: Text(widget.items[i],
                        textAlign: TextAlign.center,
                        style: style.copyWith(fontWeight: FontWeight.w700)),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ]),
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
      board: (_, __) => GridView.count(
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
                      : Semantics(
                          label: 'بطاقة مقلوبة',
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Image.asset('assets/brand/mark_gold.png',
                                cacheWidth: 200,
                                excludeFromSemantics: true,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink()),
                          ),
                        ),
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
      board: (context, room) => Column(children: [
        Builder(builder: (context) {
          // اللوحة كلها على الشاشة ومعها زر المسح، فلا يُمرَّر أثناء الرسم.
          final side =
              min(min(room.width, 340.0), max(200.0, room.height - 60));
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
