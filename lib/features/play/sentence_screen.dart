import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/entry_card.dart';
import '../../core/widgets/read_along_text.dart';
import '../../core/widgets/speak_button.dart';
import '../../core/widgets/stars_won.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/read_along.dart';
import '../../domain/sentence_builder.dart';
import '../lesson/game_steps.dart';
import 'picture_beside.dart';

/// جمل «رتّب الجملة» من ملف المحتوى.
final sentenceBankProvider = FutureProvider<SentenceBank>((ref) async =>
    SentenceBank.parse(await rootBundle.loadString(sentenceBankAsset)));

/// المستوى المناسب لعمر الطفل أول مرة.
SentenceLevel sentenceLevelFor(AgeBand? band) => switch (band) {
      AgeBand.buraem || AgeBand.atfal || null => SentenceLevel.easy,
      AgeBand.nashia => SentenceLevel.medium,
      AgeBand.murahiqun => SentenceLevel.hard,
    };

/// رمز كل مستوى بلا كلمات: نبتة، فرع، شجرة (مثل باقي الألعاب).
String _levelIcon(SentenceLevel l) => switch (l) {
      SentenceLevel.easy => '🌱',
      SentenceLevel.medium => '🌿',
      SentenceLevel.hard => '🌳',
    };

const _paper = Color(0xFFEEF4FF);
const _indigo = Color(0xFF4F6BD8);
const _green = Color(0xFF55AE3F);
const _edge = Color(0xFFC3D3F2);

/// مدخل «رتّب الجملة» في قسم العربية لمن يقرأ.
class SentenceEntryTile extends StatelessWidget {
  const SentenceEntryTile({super.key, this.compact = false});

  /// بطاقة صغيرة في صف المداخل (قسم العربية للأطفال والناشئة).
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? EntryCard(
          tapKey: const Key('open_sentences'),
          color: _indigo,
          emoji: '🧩',
          first: 'رتّب',
          second: 'الجملة',
          onTap: () => context.push('/sentences'),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Tactile(
            tapKey: const Key('open_sentences'),
            color: _indigo,
            onTap: () => context.push('/sentences'),
            child: const Row(
              children: [
                EmojiOrText('🧩', size: 34),
                SizedBox(width: 12),
                Expanded(
                  child: Text('أرتّب كلمات الجملة',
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

/// «رتّب الجملة»: كلمات جملة مخلوطة تحت صورتها، والطفل يلمسها بالترتيب فتنزل
/// في أماكنها. اللمسة الخطأ تهزّ الكلمة فقط، وبعد خطأين في المكان نفسه تلمع
/// الكلمة الصحيحة. حين تكتمل الجملة تُقرأ بصوتها وتتلوّن كل كلمة وهي تُنطق.
class SentenceGameScreen extends ConsumerStatefulWidget {
  const SentenceGameScreen({super.key, this.seed});

  /// للاختبارات والمعاينة: الجمل نفسها في كل تشغيل.
  final int? seed;

  @override
  ConsumerState<SentenceGameScreen> createState() => _SentenceState();
}

class _SentenceState extends ConsumerState<SentenceGameScreen> {
  late final Random _rnd = widget.seed == null ? Random() : Random(widget.seed);
  late final LessonAudio _audio;
  StreamSubscription<Duration>? _progress;
  SentenceRound? _round;
  SentenceBook _book = const SentenceBook();
  int? _loadedFor;

  /// عدد الهزّات لكل كلمة: كل لمسة خطأ هزّة جديدة.
  final _shakes = <int, int>{};

  /// القراءة مع الصوت: الجملة تُقرأ الآن، والكلمة التي تُنطق.
  bool _saying = false;
  int _word = -1;

  /// يزيد مع كل مقطع أو إسكات، فلا يُطفئ مقطعٌ قديم انتهى تلوينَ الجديد.
  int _clipRun = 0;

  /// على الشاشة الصغيرة تنزل الصفحة بعد الحل حتى تظهر الجملة والقاعدة.
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _audio = ref.read(lessonAudioProvider);
    if (_audio case final AudioProgress p) {
      _progress = p.position.listen(_onPosition);
    }
  }

  @override
  void dispose() {
    _progress?.cancel();
    if (_saying) _audio.stop();
    _scroll.dispose();
    super.dispose();
  }

  /// بعد اكتمال الجملة: ما تحت الشاشة (الترتيب الأول والقاعدة) يصعد إليها.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (end <= _scroll.offset) return;
      if (MediaQuery.of(context).disableAnimations) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(end,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic);
      }
    });
  }

  /// جملة جديدة تبدأ من أعلى الصفحة وصورتها ظاهرة.
  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _load(int childId) {
    if (_loadedFor == childId) return;
    _loadedFor = childId;
    ref
        .read(settingsRepositoryProvider)
        .read(SentenceBook.key(childId))
        .then(SentenceBook.decode)
        .catchError((Object _) => const SentenceBook())
        .then((b) {
      if (mounted && _loadedFor == childId) setState(() => _book = b);
    });
  }

  SentenceRound _deal(SentenceBank bank, SentenceLevel l,
          {Set<String> avoid = const {}}) =>
      SentenceRound.start(bank, l,
          avoid: avoid, random: _rnd, shuffle: GameShuffle.enabled);

  /// يقرأ الجملة بصوتها، وتتلوّن الكلمة التي تُنطق.
  void _say(ArabicSentence s) {
    final clip = s.audio;
    if (clip == null) return;
    final run = ++_clipRun;
    setState(() {
      _saying = true;
      _word = -1;
    });
    _audio.playAsset(clip).then((_) {
      if (mounted && run == _clipRun) _quiet();
    });
  }

  void _hush() {
    if (!_saying) return;
    _clipRun++;
    _quiet();
    _audio.stop();
  }

  void _quiet() {
    if (!_saying && _word == -1) return;
    setState(() {
      _saying = false;
      _word = -1;
    });
  }

  void _onPosition(Duration d) {
    final marks = _round?.current.audioMarks;
    if (!mounted || !_saying || marks == null) return;
    // سبق خفيف: تتلوّن الكلمة مع أول صوتها لا بعده.
    final w = wordAt(marks, d.inMilliseconds + 80);
    if (w != _word) setState(() => _word = w);
  }

  void _start(SentenceBank bank, SentenceLevel l) {
    Sfx.play(SfxSound.step);
    _hush();
    _toTop();
    setState(() {
      _round = _deal(bank, l, avoid: {...?_round?.sentences.map((s) => s.id)});
      _shakes.clear();
    });
  }

  void _next() {
    Sfx.play(SfxSound.step);
    _hush();
    _toTop();
    setState(() {
      _round?.next();
      _shakes.clear();
    });
  }

  void _tap(SentenceTile t, int? childId) {
    final r = _round;
    if (r == null) return;
    switch (r.tap(t.id)) {
      case SentenceTap.ignored:
        return;
      case SentenceTap.right:
        Sfx.play(SfxSound.pop);
      case SentenceTap.wrong:
        Sfx.play(SfxSound.tap);
        _shakes[t.id] = (_shakes[t.id] ?? 0) + 1;
      case SentenceTap.sentence:
        Sfx.play(SfxSound.correct);
        _say(r.current);
        _reveal();
        if (r.done) {
          Sfx.play(SfxSound.cheer);
          if (childId != null) {
            final book = _book.record(r.level, r.stars);
            _book = book;
            ref
                .read(settingsRepositoryProvider)
                .write(SentenceBook.key(childId), book.encode())
                .catchError((Object _) {});
          }
        }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final kid = ref.watch(selectedChildProvider);
    final bank = ref.watch(sentenceBankProvider);
    const bar = _Bar();
    // المستوى الأول حسب العمر، فننتظر معرفة الطفل والجمل قبل أول دور.
    if ((kid.isLoading && !kid.hasValue) ||
        (bank.isLoading && !bank.hasValue)) {
      return const Scaffold(
        backgroundColor: _paper,
        appBar: bar,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final b = bank.valueOrNull;
    if (b == null) {
      return const Scaffold(
        backgroundColor: _paper,
        appBar: bar,
        body: Center(child: Text('تعذّر تحميل الجمل')),
      );
    }
    final child = kid.valueOrNull;
    if (child != null) _load(child.id);
    final r = _round ??= _deal(b, sentenceLevelFor(child?.band()));
    final done = r.sentenceDone;
    // رتّبها الطفل ترتيبًا صحيحًا آخر: تبقى جملته، وتحتها الترتيب الأول بصوته.
    final other = (r.matched ?? 0) > 0;
    return Scaffold(
      backgroundColor: _paper,
      appBar: bar,
      body: ConfettiBurst(
        key: ValueKey('sentence_confetti_${r.hashCode}_${r.done}'),
        play: r.done,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    for (final l in SentenceLevel.values) ...[
                      Expanded(
                        child: _LevelChip(
                          level: l,
                          selected: l == r.level,
                          stars: _book.starsOf(l),
                          onTap: () => _start(b, l),
                        ),
                      ),
                      if (l != SentenceLevel.values.last)
                        const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
              _Progress(round: r),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                    done
                        ? 'أحسنت! جملة صحيحة'
                        : 'المس الكلمات بالترتيب لتصير جملة',
                    key: const Key('sentence_hint'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: max(0, box.maxHeight - 20)),
                      child: PictureBeside(
                        area: box.biggest,
                        picture: _Picture(
                          key: ValueKey('sentence_pic_${r.index}'),
                          emoji: r.current.emoji,
                          small: !r.level.voweled,
                          // قبل الحل يُسمع في السهل وحده: في غيره يكشف الإجابة.
                          onSpeak: !done && r.level.voweled
                              ? () => _say(r.current)
                              : null,
                        ),
                        gap: 12,
                        children: [
                          if (!done || other) _Slots(round: r),
                          if (done) ...[
                            if (other)
                              const Padding(
                                padding: EdgeInsets.only(top: 14),
                                child: Text('ويصحّ أيضًا:',
                                    key: Key('sentence_also'),
                                    style: TextStyle(
                                        color: AppColors.navy,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700)),
                              ),
                            const SizedBox(height: 10),
                            _Solved(
                              sentence: r.current,
                              word: _saying ? _word : -1,
                              onSpeak: () => _say(r.current),
                            ),
                            if (r.current.tip case final tip?)
                              Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: _Tip(text: tip),
                              ),
                          ] else ...[
                            const SizedBox(height: 16),
                            _Tiles(
                              round: r,
                              shakes: _shakes,
                              onTap: (t) => _tap(t, child?.id),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // الزر يظهر حين تكتمل الجملة فقط، فتأخذ البطاقات مكانه قبلها.
              if (done)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: r.done
                      ? _DonePanel(
                          stars: r.stars,
                          onAgain: () => _start(b, r.level),
                          onHarder: r.level == SentenceLevel.hard
                              ? null
                              : () => _start(
                                  b, SentenceLevel.values[r.level.index + 1]),
                        )
                      : _NextButton(onTap: _next),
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
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: const Text('رتّب الجملة'),
      );
}

/// الكلمة كما تظهر على البطاقة: مشكولة في السهل، وبلا تشكيل في غيره.
String _shown(SentenceRound r, String word) =>
    r.level.voweled ? word : withoutHarakat(word);

/// كلمة على بطاقتها أو في مكانها: بحجمها مهما كبر خط الجهاز.
TextStyle _wordStyle(double size) => TextStyle(
    color: AppColors.navy,
    fontSize: size,
    height: 1.5,
    fontWeight: FontWeight.w800);

/// الحشوة فوق كلمات الجملة وتحتها، ومعها مكان تشكيلها: واحدة لها كلها.
EdgeInsets _wordRoom(
        BuildContext context, SentenceRound r, double size, double least) =>
    roomForMarks(context, [for (final t in r.tiles) _shown(r, t.word)],
        _wordStyle(size), least,
        scaler: TextScaler.noScaling);

/// خمس نقاط: الجمل التي رتّبها الطفل في هذا الدور.
class _Progress extends StatelessWidget {
  const _Progress({required this.round});

  final SentenceRound round;

  @override
  Widget build(BuildContext context) {
    final total = round.sentences.length;
    return Semantics(
      container: true,
      label: 'رتّبت ${displayDigits(round.solved)} من ${displayDigits(total)}',
      child: Row(
        key: const Key('sentence_progress'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == round.index && !round.sentenceDone ? 26 : 14,
              height: 14,
              decoration: BoxDecoration(
                color: i < round.solved
                    ? _green
                    : i == round.index
                        ? _indigo
                        : AppColors.navy.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
        ],
      ),
    );
  }
}

/// صورة الجملة في بطاقة بيضاء، وزر يُسمعها في المستوى السهل.
class _Picture extends StatelessWidget {
  const _Picture({
    super.key,
    required this.emoji,
    required this.onSpeak,
    this.small = false,
  });

  final String emoji;
  final VoidCallback? onSpeak;

  /// أصغر حين تطول الجملة، فتبقى البطاقات كلها في الشاشة على هاتف صغير.
  final bool small;

  @override
  Widget build(BuildContext context) => PopIn(
        child: Container(
          width: small ? 132 : 160,
          height: small ? 100 : 128,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: _edge, width: 3),
            boxShadow: [
              BoxShadow(
                  color: _indigo.withValues(alpha: 0.18),
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Stack(
            children: [
              Center(
                child: Semantics(
                  label: 'صورة',
                  child: EmojiOrText(emoji, size: small ? 58 : 74),
                ),
              ),
              if (onSpeak != null)
                PositionedDirectional(
                  bottom: 8,
                  end: 8,
                  child: SpeakButton(
                      key: const Key('sentence_listen'),
                      label: 'اسمع الجملة',
                      onTap: onSpeak!,
                      size: 22),
                ),
            ],
          ),
        ),
      );
}

/// أماكن كلمات الجملة: الممتلئ فيه كلمته، والذي عليه الدور بإطار ذهبي.
class _Slots extends StatelessWidget {
  const _Slots({required this.round});

  final SentenceRound round;

  @override
  Widget build(BuildContext context) {
    final r = round;
    const size = 23.0;
    final room = _wordRoom(context, r, size, 5.5);
    // المكان الفارغ بارتفاع الممتلئ، فلا يتحرك ما تحته حين تنزل فيه الكلمة.
    final height = textHeight(context, 'ا', _wordStyle(size), double.infinity,
            scaler: TextScaler.noScaling) +
        room.vertical +
        4;
    return Wrap(
      key: const Key('sentence_slots'),
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 10,
      children: [
        for (var i = 0; i < r.length; i++)
          Container(
            key: Key('sentence_slot_$i'),
            constraints:
                BoxConstraints(minWidth: 60, minHeight: max(50, height)),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: i < r.filled ? Colors.white : const Color(0xFFDCE6FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: i == r.filled
                    ? AppColors.gold
                    : i < r.filled
                        ? _green
                        : _edge,
                width: i == r.filled ? 3.5 : 2,
              ),
            ),
            // المكان الفارغ بعرضه الأدنى، والممتلئ بعرض كلمته (لا يمتدّ للسطر كله).
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: i < r.filled
                  ? PopIn(
                      child: Padding(
                        padding: room,
                        child: Text(_shown(r, r.placed[i].word),
                            textScaler: TextScaler.noScaling,
                            style: _wordStyle(size)),
                      ),
                    )
                  : null,
            ),
          ),
      ],
    );
  }
}

/// الجملة اكتملت: تُكتب مشكولة كاملة، وتتلوّن كلمتها مع الصوت.
class _Solved extends StatelessWidget {
  const _Solved({
    required this.sentence,
    required this.word,
    required this.onSpeak,
  });

  final ArabicSentence sentence;
  final int word;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) => PopIn(
        child: Container(
          key: const Key('sentence_solved'),
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFE3F6DC),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _green, width: 2.5),
          ),
          child: Column(
            children: [
              ReadAlongText(sentence.text,
                  word: word,
                  style: const TextStyle(
                      color: Color(0xFF2E7D32),
                      fontSize: 30,
                      height: 1.8,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: _green, size: 34),
                  if (sentence.audio != null) ...[
                    const SizedBox(width: 14),
                    SpeakButton(
                        key: const Key('sentence_speak'),
                        label: 'اسمع الجملة',
                        onTap: onSpeak,
                        size: 24),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
}

/// قاعدة قصيرة بعد الحل: لماذا لا تصلح الكلمة الزائدة.
class _Tip extends StatelessWidget {
  const _Tip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('sentence_tip'),
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6D8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF0D27C), width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const EmojiOrText('💡', size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      height: 1.6,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// كلمات الجملة (ومعها الزائدة) مخلوطة؛ ما وُضع منها يختفي ويبقى مكانه.
class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.round,
    required this.shakes,
    required this.onTap,
  });

  final SentenceRound round;
  final Map<int, int> shakes;
  final ValueChanged<SentenceTile> onTap;

  @override
  Widget build(BuildContext context) {
    final hint = round.hint;
    const size = 24.0;
    final room = _wordRoom(context, round, size, 4);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final t in round.tiles)
          _Shake(
            key: ValueKey('shake_${t.id}_${shakes[t.id] ?? 0}'),
            play: (shakes[t.id] ?? 0) > 0,
            child: Visibility(
              visible: !t.used,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Semantics(
                label: withoutHarakat(t.word),
                button: true,
                excludeSemantics: true,
                onTap: t.used ? null : () => onTap(t),
                child: _Glow(
                  key: ValueKey('glow_${t.id}_${hint == t.id}'),
                  on: hint == t.id,
                  child: Tactile(
                    tapKey: Key('sentence_tile_${t.id}'),
                    color:
                        hint == t.id ? const Color(0xFFFFF1C2) : Colors.white,
                    border: hint == t.id ? AppColors.gold : _edge,
                    gradient: false,
                    radius: 18,
                    depth: 5,
                    sound: false,
                    padding: room + const EdgeInsets.symmetric(horizontal: 16),
                    onTap: t.used ? null : () => onTap(t),
                    child: Text(_shown(round, t.word),
                        textScaler: TextScaler.noScaling,
                        style: _wordStyle(size)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// الكلمة الصحيحة تكبر وتصغر قليلًا مرتين لتلفت النظر (مرة واحدة، بلا تكرار).
class _Glow extends StatelessWidget {
  const _Glow({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1200),
      builder: (context, v, c) =>
          Transform.scale(scale: 1 + 0.08 * sin(v * pi * 2).abs(), child: c),
      child: child,
    );
  }
}

/// هزّة قصيرة يمينًا ويسارًا للكلمة الخطأ.
class _Shake extends StatelessWidget {
  const _Shake({super.key, required this.play, required this.child});

  final bool play;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!play) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (context, v, c) => Transform.translate(
        offset: Offset(sin(v * pi * 6) * 7 * (1 - v), 0),
        child: c,
      ),
      child: child,
    );
  }
}

class _NextButton extends StatelessWidget {
  const _NextButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Tactile(
          tapKey: const Key('sentence_next'),
          color: _green,
          radius: 30,
          depth: 6,
          padding: const EdgeInsets.symmetric(vertical: 14),
          onTap: onTap,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text('الجملة التالية',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800)),
              ),
              SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 26),
            ],
          ),
        ),
      );
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.level,
    required this.selected,
    required this.stars,
    required this.onTap,
  });

  final SentenceLevel level;
  final bool selected;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: switch (level) {
          SentenceLevel.easy => 'سهل',
          SentenceLevel.medium => 'متوسط',
          SentenceLevel.hard => 'صعب',
        },
        selected: selected,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          tapKey: Key('sentence_level_${level.name}'),
          color: selected ? _indigo : Colors.white,
          gradient: selected,
          radius: 20,
          depth: 5,
          padding: const EdgeInsets.symmetric(vertical: 6),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmojiOrText(_levelIcon(level), size: 28),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 1; s <= 3; s++)
                    s <= stars
                        ? const Icon3D('star', size: 14)
                        : Icon(Icons.star_rounded,
                            size: 14,
                            color: (selected ? Colors.white : AppColors.navy)
                                .withValues(alpha: 0.25)),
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
        key: const Key('sentence_done'),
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
              key: const Key('sentence_again'),
              icon: Icons.refresh_rounded,
              label: 'جمل جديدة',
              color: const Color(0xFFE0628A),
              onTap: onAgain,
            ),
            if (onHarder != null) ...[
              const SizedBox(width: 8),
              _PanelButton(
                key: const Key('sentence_harder'),
                icon: Icons.trending_up_rounded,
                label: 'مستوى أصعب',
                color: _indigo,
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
