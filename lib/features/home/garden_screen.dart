import '../../core/widgets/emoji3d.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/garden.dart';

/// حديقتي: نجوم الطفل تنبت نباتات تكبر، وتزورها مخلوقات عند المحطات.
/// للبراعم: بلا كلمات، الأرقام والصور فقط.
class GardenScreen extends ConsumerWidget {
  const GardenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final stars = child?.stars ?? 0;
    final textFree = child?.band() == AgeBand.buraem;
    final g = GardenState.fromStars(stars);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : const Text('حديقتي'),
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFBFE3F5), Color(0xFFE8F5FB), Color(0xFFCFEAB8)],
            stops: [0, 0.45, 0.46],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(g: g, stars: stars, textFree: textFree),
                const SizedBox(height: 18),
                _Bed(g: g),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «باقي نجمة واحدة / نجمتان / 3 نجوم».
String _left(int n) => switch (n) {
      1 => 'باقي نجمة واحدة',
      2 => 'باقي نجمتان',
      _ => 'باقي ${displayDigits(n)} نجوم',
    };

class _Header extends StatelessWidget {
  const _Header({required this.g, required this.stars, required this.textFree});

  final GardenState g;
  final int stars;
  final bool textFree;

  @override
  Widget build(BuildContext context) {
    final growing = g.plants.where((p) => !p.bloomed).firstOrNull;
    return Row(
      children: [
        const Mascot(size: 96, pose: MascotPose.point),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon3D('star', size: 34),
                const SizedBox(width: 6),
                Text(displayDigits(stars),
                    key: const Key('garden_stars'),
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 30,
                        fontWeight: FontWeight.w800)),
                const SizedBox(width: 14),
                Text('${displayDigits(g.bloomed)} ',
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                EmojiOrText('🌷', size: 22),
              ]),
              if (growing != null) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Text(growing.glyph, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GlossyBar(
                      key: const Key('garden_next'),
                      value: growing.growth / GardenState.starsPerPlant,
                      height: 12,
                      color: AppColors.leaf,
                      track: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(growing.kind, style: const TextStyle(fontSize: 20)),
                ]),
                if (!textFree)
                  Text(
                    '${_left(g.toNextBloom)} وتتفتح زهرتك الجديدة',
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.75),
                        fontSize: 15,
                        fontWeight: FontWeight.w700),
                  ),
              ] else if (!textFree)
                const Text('اكتملت حديقتك! ما شاء الله',
                    style: TextStyle(
                        color: AppColors.leaf,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ],
    );
  }
}

/// أحواض الحديقة: النباتات في صفوف على العشب، والزوّار يطيرون فوقها.
class _Bed extends StatelessWidget {
  const _Bed({required this.g});

  final GardenState g;

  @override
  Widget build(BuildContext context) {
    final r = Random(7);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF8CC269),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF6FA64E), width: 3),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF4E7D36).withValues(alpha: 0.5),
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          if (g.visitors.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                key: const Key('garden_visitors'),
                spacing: 18,
                children: [
                  for (final v in g.visitors)
                    Transform.translate(
                      offset: Offset(0, r.nextDouble() * 10 - 5),
                      child: PopIn(
                          child: Text(v, style: const TextStyle(fontSize: 34))),
                    ),
                ],
              ),
            ),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (var i = 0; i < GardenState.maxPlants; i++)
                _Plot(
                  key: Key('garden_plot_$i'),
                  plant: i < g.plants.length ? g.plants[i] : null,
                  index: i,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Plot extends StatelessWidget {
  const _Plot({super.key, required this.plant, required this.index});

  final GardenPlant? plant;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = plant;
    return Container(
      decoration: BoxDecoration(
        color: p == null ? const Color(0xFF7FB35C) : const Color(0xFFA0754E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                p == null ? const Color(0xFF75A853) : const Color(0xFF8A6240),
            width: 2),
      ),
      alignment: Alignment.center,
      child: p == null
          ? null
          : PopIn(
              delayMs: index * 40,
              child: Text(p.glyph,
                  style: TextStyle(fontSize: p.bloomed ? 40 : 30)),
            ),
    );
  }
}
