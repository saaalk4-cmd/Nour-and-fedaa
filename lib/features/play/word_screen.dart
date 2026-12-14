import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/speak_button.dart';
import '../../core/widgets/tactile.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/word_builder.dart';
import '../lesson/game_steps.dart';

/// المستوى المناسب لعمر الطفل أول مرة.
WordLevel wordLevelFor(AgeBand? band) => switch (band) {
      AgeBand.buraem || AgeBand.atfal || null => WordLevel.easy,
      AgeBand.nashia => WordLevel.medium,
      AgeBand.murahiqun => WordLevel.hard,
    };

/// رمز كل مستوى بلا كلمات: نبتة، فرع، شجرة (مثل باقي الألعاب).
String _levelIcon(WordLevel l) => switch (l) {
      WordLevel.easy => '🌱',
      WordLevel.medium => '🌿',
      WordLevel.hard => '🌳',
    };

const _paper = Color(0xFFFFF4E0);
const _orange = Color(0xFFEE9530);
const _green = Color(0xFF55AE3F);

/// «ركّب اسم الصورة»: صورة، والطفل يلمس حروف اسمها بالترتيب فتنزل في
/// أماكنها. اللمسة الخطأ تهزّ الحرف فقط، والنجوم حسب الأخطاء.
class WordGameScreen extends ConsumerStatefulWidget {
  const WordGameScreen({super.key, this.seed});

  /// للاختبارات والمعاينة: الكلمات نفسها في كل تشغيل.
  final int? seed;

  @override
  ConsumerState<WordGameScreen> createState() => _WordState();
}

class _WordState extends ConsumerState<WordGameScreen> {
  late final Random _rnd = widget.seed == null ? Random() : Random(widget.seed);
  WordRound? _round;
  WordBook _book = const WordBook();
  int? _loadedFor;
  LessonAudio? _audio;

  /// عدد الهزّات لكل حرف: كل لمسة خطأ هزّة جديدة.
  final _shakes = <int, int>{};

  @override
  void dispose() {
    _audio?.stop();
    super.dispose();
  }

  void _load(int childId) {
    if (_loadedFor == childId) return;
    _loadedFor = childId;
    ref
        .read(settingsRepositoryProvider)
        .read(WordBook.key(childId))
        .then(WordBook.decode)
        .catchError((Object _) => const WordBook())
        .then((b) {
      if (mounted && _loadedFor == childId) setState(() => _book = b);
    });
  }

  WordRound _deal(WordLevel l, {Set<String> avoid = const {}}) =>
      WordRound.start(l,
          avoid: avoid, random: _rnd, shuffle: GameShuffle.enabled);

  void _say(PictureWord w) {
    final clip = w.clip;
    if (clip == null) return;
    final audio = _audio ?? ref.read<LessonAudio>(lessonAudioProvider);
    _audio = audio;
    audio.playAsset(clip);
  }

  void _start(WordLevel l) {
    Sfx.play(SfxSound.step);
    setState(() {
      _round = _deal(l, avoid: {...?_round?.words.map((w) => w.word)});
      _shakes.clear();
    });
  }

  void _next() {
    Sfx.play(SfxSound.step);
    setState(() {
      _round?.next();
      _shakes.clear();
    });
  }

  void _tap(WordTile t, int? childId) {
    final r = _round;
    if (r == null) return;
    switch (r.tap(t.id)) {
      case TileResult.ignored:
        return;
      case TileResult.right:
        Sfx.play(SfxSound.pop);
      case TileResult.wrong:
        Sfx.play(SfxSound.tap);
        _shakes[t.id] = (_shakes[t.id] ?? 0) + 1;
      case TileResult.word:
        Sfx.play(SfxSound.correct);
        _say(r.current);
        if (r.done) {
          Sfx.play(SfxSound.cheer);
          if (childId != null) {
            final book = _book.record(r.level, r.stars);
            _book = book;
            ref
                .read(settingsRepositoryProvider)
                .write(WordBook.key(childId), book.encode())
                .catchError((Object _) {});
          }
        }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(selectedChildProvider);
    // المستوى الأول حسب العمر، فننتظر معرفة الطفل قبل أول دور.
    if (async.isLoading && !async.hasValue) {
      return const Scaffold(
        backgroundColor: _paper,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final child = async.valueOrNull;
    if (child != null) _load(child.id);
    final band = child?.band();
    // من لا يقرأ بعد يلعب بالصورة والصوت بلا جمل.
    final textFree = band == AgeBand.buraem;
    final r = _round ??= _deal(wordLevelFor(band));
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : const Text('ركّب اسم الصورة'),
      ),
      body: ConfettiBurst(
        key: ValueKey('word_confetti_${r.hashCode}_${r.done}'),
        play: r.done,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    for (final l in WordLevel.values) ...[
                      Expanded(
                        child: _LevelChip(
                          level: l,
                          selected: l == r.level,
                          stars: _book.starsOf(l),
                          onTap: () => _start(l),
                        ),
                      ),
                      if (l != WordLevel.values.last) const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
              _Progress(round: r),
              if (!textFree)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                      r.wordDone
                          ? 'أحسنت! هذا اسمها'
                          : 'المس حروف اسمها بالترتيب',
                      key: const Key('word_hint'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: max(0, box.maxHeight - 20)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Picture(
                            key: ValueKey('word_pic_${r.index}'),
                            word: r.current,
                            onSpeak: () => _say(r.current),
                          ),
                          const SizedBox(height: 16),
                          if (r.wordDone)
                            _Solved(word: r.current)
                          else
                            _Slots(round: r),
                          const SizedBox(height: 18),
                          if (!r.wordDone)
                            _Tiles(
                              round: r,
                              shakes: _shakes,
                              onTap: (t) => _tap(t, child?.id),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: r.done
                    ? _DonePanel(
                        stars: r.stars,
                        onAgain: () => _start(r.level),
                        onHarder: r.level == WordLevel.hard
                            ? null
                            : () => _start(WordLevel.values[r.level.index + 1]),
                      )
                    : r.wordDone
                        ? _NextButton(onTap: _next)
                        : const SizedBox(height: 64),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// خمس نقاط: الكلمات التي ركّبها الطفل في هذا الدور.
class _Progress extends StatelessWidget {
  const _Progress({required this.round});

  final WordRound round;

  @override
  Widget build(BuildContext context) {
    final total = round.words.length;
    return Semantics(
      container: true,
      label: 'ركّبت ${displayDigits(round.solved)} من ${displayDigits(total)}',
      child: Row(
        key: const Key('word_progress'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == round.index && !round.wordDone ? 26 : 14,
              height: 14,
              decoration: BoxDecoration(
                color: i < round.solved
                    ? _green
                    : i == round.index
                        ? _orange
                        : AppColors.navy.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
        ],
      ),
    );
  }
}

/// الصورة كبيرة في بطاقة بيضاء، وزر يُسمع اسمها.
class _Picture extends StatelessWidget {
  const _Picture({super.key, required this.word, required this.onSpeak});

  final PictureWord word;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) => PopIn(
        child: Container(
          width: 190,
          height: 170,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFF6D9A8), width: 3),
            boxShadow: [
              BoxShadow(
                  color: _orange.withValues(alpha: 0.25),
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Stack(
            children: [
              Center(
                child: Semantics(
                  label: 'صورة',
                  child: EmojiOrText(word.emoji, size: 104),
                ),
              ),
              PositionedDirectional(
                bottom: 8,
                end: 8,
                child: SpeakButton(
                    key: const Key('word_speak'),
                    label: 'اسمع الكلمة',
                    onTap: onSpeak,
                    size: 24),
              ),
            ],
          ),
        ),
      );
}

/// أماكن حروف الكلمة: الممتلئ فيه حرفه، والذي عليه الدور بإطار ذهبي.
class _Slots extends StatelessWidget {
  const _Slots({required this.round});

  final WordRound round;

  @override
  Widget build(BuildContext context) {
    final letters = round.current.letters;
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final w = min(62.0, (box.maxWidth - gap * (letters.length - 1)) / 6);
      return Row(
        key: const Key('word_slots'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < letters.length; i++) ...[
            if (i > 0) const SizedBox(width: gap),
            Container(
              key: Key('word_slot_$i'),
              width: w,
              height: w * 1.15,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    i < round.filled ? Colors.white : const Color(0xFFFFE9C4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: i == round.filled
                      ? AppColors.gold
                      : i < round.filled
                          ? _green
                          : const Color(0xFFF1D3A2),
                  width: i == round.filled ? 3.5 : 2,
                ),
              ),
              child: i < round.filled
                  ? PopIn(
                      child: Text(letters[i],
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                              color: AppColors.navy,
                              fontSize: w * 0.58,
                              height: 1.2,
                              fontWeight: FontWeight.w800)),
                    )
                  : null,
            ),
          ],
        ],
      );
    });
  }
}

/// الكلمة اكتملت: تُكتب موصولة مشكولة كما في الدرس.
class _Solved extends StatelessWidget {
  const _Solved({required this.word});

  final PictureWord word;

  @override
  Widget build(BuildContext context) => PopIn(
        child: Container(
          key: const Key('word_solved'),
          padding: const EdgeInsets.fromLTRB(26, 4, 26, 4),
          decoration: BoxDecoration(
            color: const Color(0xFFE3F6DC),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _green, width: 2.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(word.voweled,
                  style: const TextStyle(
                      color: Color(0xFF2E7D32),
                      fontSize: 44,
                      height: 1.5,
                      fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              const Icon(Icons.check_circle_rounded, color: _green, size: 34),
            ],
          ),
        ),
      );
}

/// حروف الكلمة (ومعها الزائدة) مخلوطة؛ ما وُضع منها يختفي ويبقى مكانه.
class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.round,
    required this.shakes,
    required this.onTap,
  });

  final WordRound round;
  final Map<int, int> shakes;
  final ValueChanged<WordTile> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // الحروف في صف واحد ما أمكن: تصغر قليلًا حين تكثر.
        // (3 = إطار البطاقة 1.5 على كل جانب)
        const gap = 8.0, frame = 3.0;
        final n = round.tiles.length;
        final w =
            ((box.maxWidth - gap * (n - 1)) / n - frame).clamp(44.0, 58.0);
        return Wrap(
          spacing: gap,
          runSpacing: 10,
          alignment: WrapAlignment.center,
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
                    label: 'حرف ${t.letter}',
                    button: true,
                    excludeSemantics: true,
                    onTap: t.used ? null : () => onTap(t),
                    child: Tactile(
                      tapKey: Key('word_tile_${t.id}'),
                      color: Colors.white,
                      border: const Color(0xFFF1D3A2),
                      gradient: false,
                      radius: 18,
                      depth: 5,
                      sound: false,
                      padding: EdgeInsets.zero,
                      onTap: t.used ? null : () => onTap(t),
                      child: SizedBox(
                        width: w,
                        height: w * 1.07,
                        child: Center(
                          child: Text(t.letter,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                  color: AppColors.navy,
                                  fontSize: w * 0.58,
                                  height: 1.2,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      });
}

/// هزّة قصيرة يمينًا ويسارًا للحرف الخطأ.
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
          tapKey: const Key('word_next'),
          color: _green,
          radius: 30,
          depth: 6,
          padding: const EdgeInsets.symmetric(vertical: 14),
          onTap: onTap,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text('الكلمة التالية',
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

  final WordLevel level;
  final bool selected;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: switch (level) {
          WordLevel.easy => 'سهل',
          WordLevel.medium => 'متوسط',
          WordLevel.hard => 'صعب',
        },
        selected: selected,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          tapKey: Key('word_level_${level.name}'),
          color: selected ? _orange : Colors.white,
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
        key: const Key('word_done'),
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
            Expanded(
              child: Row(
                children: [
                  for (var s = 1; s <= 3; s++)
                    s <= stars
                        ? PopIn(
                            delayMs: 120 * s,
                            child: const Icon3D('star', size: 34))
                        : Icon(Icons.star_rounded,
                            size: 34,
                            color: AppColors.navy.withValues(alpha: 0.15)),
                ],
              ),
            ),
            _PanelButton(
              key: const Key('word_again'),
              icon: Icons.refresh_rounded,
              label: 'كلمات جديدة',
              color: const Color(0xFFE0628A),
              onTap: onAgain,
            ),
            if (onHarder != null) ...[
              const SizedBox(width: 8),
              _PanelButton(
                key: const Key('word_harder'),
                icon: Icons.trending_up_rounded,
                label: 'مستوى أصعب',
                color: _orange,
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

/// صورة وكلمتها على بطاقة «ركن اللعب».
class WordPeek extends StatelessWidget {
  const WordPeek({super.key});

  @override
  Widget build(BuildContext context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmojiOrText('🍎', size: 30),
          SizedBox(width: 4),
          Text('تفاح',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                  color: Color(0xFFC0571F),
                  fontSize: 26,
                  height: 1.2,
                  fontWeight: FontWeight.w800)),
        ],
      );
}
