import 'dart:ui' as ui;
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/garden_world.dart';

/// حديقتي: يبني الطفل حديقته بالنجوم التي جمعها من الدروس. يشتري من المتجر
/// زرعًا وشجرًا وزينة (رسومات كانفا بلا نص ولا أشخاص) ويضعها حيث يحب بالسحب،
/// ولو سحب قطعة إلى المتجر رجعت وعادت نجومها. تُحفظ على الجهاز فقط.
/// للبراعم: بلا كلمات، الصور والأرقام فقط.
class GardenScreen extends ConsumerStatefulWidget {
  const GardenScreen({super.key});

  @override
  ConsumerState<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends ConsumerState<GardenScreen> {
  GardenWorld? _world;
  int? _loadedFor;

  /// القطعة المختارة في المتجر (لمسة تختار، والثانية تشتري).
  String? _picked;

  /// القطعة التي يسحبها الطفل الآن، وموضع إصبعه بلا حدود (نسبة من الحديقة).
  /// القطعة تتبع الإصبع وتقف عند حدود العشب، ولو نزل الإصبع للمتجر ترجع.
  int? _dragging;
  double _rawX = 0, _rawY = 0;

  /// آخر قطعة اشتُريت (تظهر بقفزة).
  int _justAdded = -1;

  /// رسالة قصيرة تحت المتجر.
  String? _note;

  Future<void> _load(int childId) async {
    _loadedFor = childId;
    // طفل آخر: لا نعرض حديقة غيره ولا نشتري قبل أن تُقرأ حديقته.
    _world = null;
    _picked = null;
    _note = null;
    String? raw;
    try {
      raw = await ref.read(settingsRepositoryProvider).read(
            GardenWorld.key(childId),
          );
    } catch (_) {}
    if (!mounted) return;
    setState(() => _world = GardenWorld.decode(raw));
  }

  void _save(int childId, GardenWorld w) {
    ref
        .read(settingsRepositoryProvider)
        .write(GardenWorld.key(childId), w.encode())
        .catchError((Object _) {});
  }

  void _tapShop(GardenItem item, int earned, int childId) {
    final world = _world ?? const GardenWorld();
    if (world.full) {
      setState(() => _note = 'حديقتك امتلأت! حرّك القطع لترتّبها');
      return;
    }
    if (!world.canBuy(item, earned)) {
      final need = item.price - world.wallet(earned);
      setState(() {
        _picked = item.id;
        _note = 'ما زلت تحتاج ${_stars(need)}. أكمل درسًا لتجمع النجوم';
      });
      return;
    }
    if (_picked != item.id) {
      Sfx.play(SfxSound.tap);
      setState(() {
        _picked = item.id;
        _note = 'المس «${item.name}» مرة أخرى للشراء';
      });
      return;
    }
    final next = world.buy(item, earned);
    Sfx.play(SfxSound.star);
    setState(() {
      _world = next;
      _picked = null;
      _justAdded = next.items.length - 1;
      _note = 'رائع! اسحب «${item.name}» إلى المكان الذي تحبه';
    });
    _save(childId, next);
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    if (child != null && _loadedFor != child.id) _load(child.id);
    final earned = child?.stars ?? 0;
    final textFree = child?.band() == AgeBand.buraem;
    final world = _world ?? const GardenWorld();
    final returning = _dragging != null && _rawY > 1.0;
    return Scaffold(
      backgroundColor: const Color(0xFFBFE3F5),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : const Text('حديقتي'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _WalletChip(stars: world.wallet(earned))),
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth, h = box.maxHeight;
              // الأبعد (الأعلى) يُرسم أولًا، فتغطيه القطع الأقرب.
              final order = [for (var i = 0; i < world.items.length; i++) i]
                ..sort((a, b) => world.items[a].y.compareTo(world.items[b].y));
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: Image.asset('assets/brand/garden/lawn.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) =>
                            const ColoredBox(color: Color(0xFF9CCB6E))),
                  ),
                  PositionedDirectional(
                    start: 10,
                    top: h * 0.14,
                    child: const Mascot(
                        size: 64, pose: MascotPose.point, interactive: true),
                  ),
                  if (world.items.isEmpty)
                    Positioned(
                      left: 24,
                      right: 24,
                      top: h * 0.45,
                      child: _EmptyHint(textFree: textFree),
                    ),
                  for (final i in order)
                    _placed(context, world, i, w, h, child?.id),
                ],
              );
            }),
          ),
          _ShopBar(
            wallet: world.wallet(earned),
            full: world.full,
            picked: _picked,
            textFree: textFree,
            note: textFree
                ? null
                : (_note ?? 'المس القطعة مرتين لتشتريها بنجومك'),
            returning: returning,
            onTap: child == null || _world == null
                ? null
                : (item) => _tapShop(item, earned, child.id),
          ),
        ],
      ),
    );
  }

  Widget _placed(BuildContext context, GardenWorld world, int i, double w,
      double h, int? childId) {
    final p = world.items[i];
    final item = gardenItemById(p.id)!;
    // أبعد = أصغر قليلًا: إحساس بالعمق.
    final size =
        min(w, h * 0.8) * 0.24 * item.size * (0.7 + 0.42 * p.y).toDouble();
    final dragging = _dragging == i;
    Widget art = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        // ظل ناعم تحت القطعة: بيضاوي مموّه، لا لوح رمادي.
        Positioned(
          bottom: -size * 0.03,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 3),
            child: Container(
              width: size * 0.62,
              height: size * 0.13,
              decoration: ShapeDecoration(
                shape: const OvalBorder(),
                color: const Color(0xFF2E4A1C)
                    .withValues(alpha: dragging ? 0.14 : 0.26),
              ),
            ),
          ),
        ),
        Image.asset(item.asset,
            width: size,
            height: size,
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            excludeFromSemantics: true,
            gaplessPlayback: true),
      ],
    );
    if (i == _justAdded) art = PopIn(child: art);
    return Positioned(
      key: ValueKey('placed_${i}_${p.id}'),
      left: p.x * w - size / 2,
      top: p.y * h - size,
      width: size,
      height: size,
      // قطعة في الحديقة تُسحب بالإصبع: صورة لقارئ الشاشة، لا زر.
      child: Semantics(
        label: item.name,
        image: true,
        excludeSemantics: true,
        child: GestureDetector(
          key: Key('garden_item_$i'),
          behavior: HitTestBehavior.opaque,
          // تلحق القطعة بالإصبع من أول لمسة، لا من بعد مسافة البدء.
          dragStartBehavior: DragStartBehavior.down,
          onTap: () => Sfx.play(SfxSound.tap),
          onPanStart: (_) => setState(() {
            _dragging = i;
            _rawX = p.x;
            _rawY = p.y;
            _note = null;
          }),
          onPanUpdate: (d) => setState(() {
            _rawX += d.delta.dx / w;
            _rawY += d.delta.dy / h;
            _world = (_world ?? world).move(i, _rawX, _rawY);
          }),
          onPanCancel: () => setState(() => _dragging = null),
          onPanEnd: (_) {
            var next = _world ?? world;
            final back = _rawY > 1.0;
            if (back) {
              next = next.remove(i);
              Sfx.play(SfxSound.step);
            }
            setState(() {
              _world = next;
              _dragging = null;
              _justAdded = -1;
              if (back)
                _note = 'أعدت «${item.name}» إلى المتجر، وعادت نجومك إليك';
            });
            if (childId != null) _save(childId, next);
          },
          child: AnimatedScale(
            scale: dragging ? 1.12 : 1,
            duration: const Duration(milliseconds: 120),
            alignment: Alignment.bottomCenter,
            child:
                Opacity(opacity: dragging && _rawY > 1 ? 0.5 : 1, child: art),
          ),
        ),
      ),
    );
  }
}

/// «نجمة واحدة / نجمتان / 3 نجوم / 11 نجمة».
String _stars(int n) => switch (n) {
      1 => 'نجمة واحدة',
      2 => 'نجمتين',
      >= 3 && <= 10 => '${displayDigits(n)} نجوم',
      _ => '${displayDigits(n)} نجمة',
    };

class _WalletChip extends StatelessWidget {
  const _WalletChip({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 10, 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.12),
                blurRadius: 8,
                offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon3D('star', size: 26),
            const SizedBox(width: 6),
            Text(displayDigits(stars),
                key: const Key('garden_stars'),
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.textFree});

  final bool textFree;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(22),
          ),
          child: textFree
              ? const EmojiOrText('👇', size: 34)
              : const Text(
                  'حديقتك تنتظرك! اختر من المتجر بالأسفل بنجومك',
                  key: Key('garden_empty'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800),
                ),
        ),
      );
}

/// المتجر: صف من القطع بأسعارها. الغالية على نجوم الطفل باهتة وعليها السعر.
class _ShopBar extends StatelessWidget {
  const _ShopBar({
    required this.wallet,
    required this.full,
    required this.picked,
    required this.textFree,
    required this.note,
    required this.returning,
    required this.onTap,
  });

  final int wallet;
  final bool full;
  final String? picked;
  final bool textFree;
  final String? note;
  final bool returning;
  final void Function(GardenItem)? onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.fromLTRB(0, 10, 0, 8 + bottom),
      decoration: BoxDecoration(
        color: returning ? const Color(0xFFFFF1C9) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.14),
              blurRadius: 16,
              offset: const Offset(0, -4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ارتفاع ثابت، سطر أو سطران مع الخط الكبير: الحديقة لا تقفز وهو يتغير
          // أثناء السحب.
          if (returning ? 'اتركها هنا لتعود إلى المتجر' : note case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: SizedBox(
                height: 24 + 30 * (textGrowth(context) - 1),
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, box) => Text(note,
                        key: const Key('garden_note'),
                        textAlign: TextAlign.center,
                        style: styleToFill(
                            context,
                            note,
                            TextStyle(
                                color: AppColors.navy.withValues(alpha: 0.8),
                                fontSize: 16,
                                height: 1.2,
                                fontWeight: FontWeight.w700),
                            box)),
                  ),
                ),
              ),
            ),
          SizedBox(
            height: 112,
            child: Stack(children: [
              _list(),
              if (returning)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: Color(0xCCFFF1C9),
                      child: Center(child: EmojiOrText('↩️', size: 48)),
                    ),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _list() => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: gardenShop.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final item = gardenShop[i];
          final can = !full && wallet >= item.price;
          final sel = picked == item.id;
          return Semantics(
            label: '${item.name}، ${_stars(item.price)}',
            button: true,
            selected: sel,
            excludeSemantics: true,
            onTap: onTap == null ? null : () => onTap!(item),
            child: GestureDetector(
              key: Key('shop_${item.id}'),
              onTap: onTap == null ? null : () => onTap!(item),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 90,
                decoration: BoxDecoration(
                  color:
                      can ? const Color(0xFFFFF7E3) : const Color(0xFFF0EDE7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: sel
                          ? (can ? AppColors.gold : AppColors.terracotta)
                          : const Color(0xFFE9E1CF),
                      width: sel ? 3 : 1.5),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                        child: Opacity(
                          opacity: can ? 1 : 0.45,
                          child: Image.asset(item.asset,
                              fit: BoxFit.contain, excludeFromSemantics: true),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: sel && can && !textFree
                          ? const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(children: [
                                Text('اشترِ',
                                    style: TextStyle(
                                        color: AppColors.leaf,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800)),
                                Icon(Icons.check_rounded,
                                    size: 18, color: AppColors.leaf),
                              ]),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon3D('star', size: 18),
                                const SizedBox(width: 3),
                                Text(displayDigits(item.price),
                                    style: TextStyle(
                                        color: can
                                            ? AppColors.navy
                                            : const Color(0xFF9A9486),
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800)),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

/// لمحة من الحديقة لبطاقات الدخول: ثلاث قطع من متجرها.
class GardenPeek extends StatelessWidget {
  const GardenPeek({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 2.1,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (i, id) in const ['tulips', 'palm', 'bunny'].indexed)
              PositionedDirectional(
                start: i * size * 0.55,
                bottom: 0,
                child: Image.asset('assets/brand/garden/$id.webp',
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) =>
                        SizedBox(width: size, height: size)),
              ),
          ],
        ),
      );
}
