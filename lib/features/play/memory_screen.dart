import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/memory_game.dart';
import '../lesson/game_steps.dart';

/// المستوى المناسب لعمر الطفل أول مرة.
MemoryLevel memoryLevelFor(AgeBand? band) => switch (band) {
      AgeBand.buraem || null => MemoryLevel.easy,
      AgeBand.atfal => MemoryLevel.medium,
      _ => MemoryLevel.hard,
    };

/// رمز كل مستوى بلا كلمات: نبتة، فرع، شجرة.
String _levelIcon(MemoryLevel l) => switch (l) {
      MemoryLevel.easy => '🌱',
      MemoryLevel.medium => '🌿',
      MemoryLevel.hard => '🌳',
    };

/// «لعبة الذاكرة»: يقلب الطفل بطاقتين، فإن تشابهتا بقيتا مكشوفتين.
class MemoryGameScreen extends ConsumerStatefulWidget {
  const MemoryGameScreen({super.key});

  @override
  ConsumerState<MemoryGameScreen> createState() => _MemoryState();
}

class _MemoryState extends ConsumerState<MemoryGameScreen> {
  MemoryRound? _round;
  MemoryBook _book = const MemoryBook();
  int? _loadedFor;
  Timer? _hide;

  /// آخر زوج متطابق (للمعة الفرح عليه).
  Set<int> _justMatched = {};

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _load(int childId, AgeBand? band) {
    if (_loadedFor == childId) return;
    _loadedFor = childId;
    _round ??= _deal(memoryLevelFor(band));
    ref
        .read(settingsRepositoryProvider)
        .read(MemoryBook.key(childId))
        .then(MemoryBook.decode)
        .catchError((Object _) => const MemoryBook())
        .then((b) {
      if (mounted && _loadedFor == childId) setState(() => _book = b);
    });
  }

  MemoryRound _deal(MemoryLevel l) =>
      MemoryRound.deal(l, shuffle: GameShuffle.enabled, random: Random());

  void _start(MemoryLevel l) {
    _hide?.cancel();
    Sfx.play(SfxSound.step);
    setState(() {
      _round = _deal(l);
      _justMatched = {};
    });
  }

  void _tap(int i, int? childId) {
    final r = _round;
    if (r == null) return;
    final res = r.flip(i);
    switch (res) {
      case FlipResult.ignored:
        return;
      case FlipResult.first:
        Sfx.play(SfxSound.tap);
      case FlipResult.match:
        Sfx.play(SfxSound.correct);
        _justMatched = {i, ...r.matched.where((k) => r.cards[k] == r.cards[i])};
        if (r.done) {
          Sfx.play(SfxSound.cheer);
          if (childId != null) {
            final b = _book.record(r.level, r.stars);
            _book = b;
            ref
                .read(settingsRepositoryProvider)
                .write(MemoryBook.key(childId), b.encode())
                .catchError((Object _) {});
          }
        }
      case FlipResult.mismatch:
        Sfx.play(SfxSound.tap);
        _hide?.cancel();
        _hide = Timer(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          setState(r.hideOpen);
        });
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(selectedChildProvider);
    // المستوى الأول حسب العمر، فننتظر معرفة الطفل قبل توزيع البطاقات.
    if (async.isLoading && !async.hasValue) {
      return const Scaffold(
        backgroundColor: Color(0xFFF4EFFC),
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final child = async.valueOrNull;
    final band = child?.band();
    if (child != null) _load(child.id, band);
    final textFree = band == AgeBand.buraem;
    final r = _round ??= _deal(memoryLevelFor(band));
    return Scaffold(
      backgroundColor: const Color(0xFFF4EFFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : const Text('لعبة الذاكرة'),
      ),
      body: ConfettiBurst(
        key: ValueKey('memory_confetti_${r.hashCode}_${r.done}'),
        play: r.done,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    for (final l in MemoryLevel.values) ...[
                      Expanded(
                        child: _LevelChip(
                          level: l,
                          selected: l == r.level,
                          stars: _book.starsOf(l),
                          onTap: () => _start(l),
                        ),
                      ),
                      if (l != MemoryLevel.values.last)
                        const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
              if (!textFree)
                Text(
                    r.done
                        ? 'وجدت كل الأزواج!'
                        : 'اقلب بطاقتين وابحث عن الصورتين المتشابهتين',
                    key: const Key('memory_hint'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: LayoutBuilder(builder: (context, box) {
                    const gap = 10.0;
                    final (:cols, :w) =
                        _memoryGrid(r.level, box.biggest, gap: gap);
                    return Center(
                      // بعرض الأعمدة تمامًا، فلا يصعد كارت من الصف التالي.
                      child: SizedBox(
                        width: cols * w + (cols - 1) * gap + 0.1,
                        child: Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          alignment: WrapAlignment.center,
                          children: [
                            for (var i = 0; i < r.cards.length; i++)
                              SizedBox(
                                width: w,
                                height: w / 0.8,
                                child: _FlipCard(
                                  key: Key('memory_card_$i'),
                                  face: r.cards[i],
                                  up: r.isUp(i),
                                  matched: r.matched.contains(i),
                                  glow: _justMatched.contains(i),
                                  onTap: () => _tap(i, child?.id),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: r.done
                    ? _DonePanel(
                        stars: r.stars,
                        moves: r.moves,
                        textFree: textFree,
                        onAgain: () => _start(r.level),
                        onHarder: r.level == MemoryLevel.hard
                            ? null
                            : () =>
                                _start(MemoryLevel.values[r.level.index + 1]),
                      )
                    : _Moves(moves: r.moves),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// أكبر بطاقة (بنسبة 4:5) تتسع لها [area]، وعدد الأعمدة. الأعمدة أعمدة المستوى
/// ما لم يكبّر غيرُها البطاقات بوضوح (التابلت بالعرض)، والصفوف كاملة دائمًا.
({int cols, double w}) _memoryGrid(MemoryLevel level, Size area,
    {required double gap}) {
  double width(int cols) {
    final rows = level.cards ~/ cols;
    return max(
        0,
        min((area.width - gap * (cols - 1)) / cols,
            (area.height - gap * (rows - 1)) / rows * 0.8));
  }

  var best = level.columns;
  for (var c = 2; c <= level.cards; c++) {
    if (level.cards % c == 0 && width(c) > width(best) * 1.15) best = c;
  }
  return (cols: best, w: width(best));
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.level,
    required this.selected,
    required this.stars,
    required this.onTap,
  });

  final MemoryLevel level;
  final bool selected;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: switch (level) {
          MemoryLevel.easy => 'سهل',
          MemoryLevel.medium => 'متوسط',
          MemoryLevel.hard => 'صعب',
        },
        selected: selected,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Tactile(
          tapKey: Key('memory_level_${level.name}'),
          color: selected ? const Color(0xFF8662CF) : Colors.white,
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

/// بطاقة تنقلب كأنها ورقة حقيقية: ظهرها كحلي بعلامة براق، ووجهها صورة.
class _FlipCard extends StatelessWidget {
  const _FlipCard({
    super.key,
    required this.face,
    required this.up,
    required this.matched,
    required this.glow,
    required this.onTap,
  });

  final String face;
  final bool up;
  final bool matched;
  final bool glow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        label: up ? 'بطاقة مكشوفة' : 'بطاقة مقلوبة',
        button: !up,
        excludeSemantics: true,
        onTap: up ? null : onTap,
        child: GestureDetector(
          onTap: onTap,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: up ? 1 : 0),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            builder: (_, v, __) {
              final showFront = v >= 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(pi * v.clamp(0.0, 1.0)),
                child: showFront
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(pi),
                        child: _front(),
                      )
                    : _back(),
              );
            },
          ),
        ),
      );

  Widget _back() => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2B3A78), AppColors.navy],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.gold, width: 3),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Image.asset('assets/brand/mark_gold.png',
            fit: BoxFit.contain,
            cacheWidth: 200,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      );

  Widget _front() => AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: matched ? const Color(0xFFEAF7E3) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: matched ? AppColors.leaf : const Color(0xFFE3D9F5),
              width: matched ? 3 : 2),
          boxShadow: [
            BoxShadow(
                color: (glow ? AppColors.gold : AppColors.navy)
                    .withValues(alpha: glow ? 0.5 : 0.12),
                blurRadius: glow ? 14 : 6,
                offset: const Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.all(8),
        child: Image.asset(memoryFaceAsset(face),
            fit: BoxFit.contain,
            cacheWidth: 256,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      );
}

class _Moves extends StatelessWidget {
  const _Moves({required this.moves});

  final int moves;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🔄', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 6),
          Text(displayDigits(moves),
              key: const Key('memory_moves'),
              style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
        ],
      );
}

class _DonePanel extends StatelessWidget {
  const _DonePanel({
    required this.stars,
    required this.moves,
    required this.textFree,
    required this.onAgain,
    required this.onHarder,
  });

  final int stars;
  final int moves;
  final bool textFree;
  final VoidCallback onAgain;
  final VoidCallback? onHarder;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('memory_done'),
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
              key: const Key('memory_again'),
              icon: Icons.refresh_rounded,
              label: 'العب مرة أخرى',
              color: const Color(0xFFE0628A),
              onTap: onAgain,
            ),
            if (onHarder != null) ...[
              const SizedBox(width: 8),
              _PanelButton(
                key: const Key('memory_harder'),
                icon: Icons.trending_up_rounded,
                label: 'مستوى أصعب',
                color: const Color(0xFF8662CF),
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
