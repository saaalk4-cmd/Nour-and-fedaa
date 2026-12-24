import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import 'lantern.dart';

/// باب «سماء حفظي» في قسم «قرآني» و«إنجازاتي»: ثلاثة فوانيس في سماء الليل،
/// وكم فانوسًا نوّر الطفل.
class HifzSkyTile extends ConsumerWidget {
  const HifzSkyTile({super.key, required this.childId});

  final int childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sky = ref.watch(hifzSkyProvider(childId)).valueOrNull;
    final lit = sky?.started ?? 0;
    return Tactile(
      tapKey: const Key('open_hifz'),
      color: const Color(0xFF26346F),
      border: const Color(0xFFDDAF68),
      radius: 26,
      padding: EdgeInsets.zero,
      onTap: () async {
        await context.push('/hifz');
        if (context.mounted) ref.invalidate(hifzSkyProvider(childId));
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: CustomPaint(
          painter: const NightSkyPainter(0),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            child: Row(
              children: [
                const ExcludeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SurahLantern(glow: 1, sealed: true, width: 34),
                      SizedBox(width: 4),
                      Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: SurahLantern(glow: 0.55, width: 28),
                      ),
                      SizedBox(width: 4),
                      SurahLantern(glow: 0, width: 24),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('سماء حفظي',
                          style: TextStyle(
                              color: Color(0xFFFFE9BE),
                              fontSize: 23,
                              height: 1.3,
                              fontWeight: FontWeight.w800)),
                      Text(
                          lit == 0
                              ? 'لكل سورة فانوس. نوّره!'
                              : 'نوّرت ${displayDigits(lit)} من ${displayDigits(sky!.lights.length)}',
                          key: const Key('hifz_tile_count'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              height: 1.4,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: Colors.white, size: 34),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
