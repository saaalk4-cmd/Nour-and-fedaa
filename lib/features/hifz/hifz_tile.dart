import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/night_tile.dart';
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
    return NightTile(
      tapKey: const Key('open_hifz'),
      onTap: () async {
        await context.push('/hifz');
        if (context.mounted) ref.invalidate(hifzSkyProvider(childId));
      },
      picture: const Row(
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
      title: 'سماء حفظي',
      line: lit == 0
          ? 'لكل سورة فانوس. نوّره!'
          : 'نوّرت ${displayDigits(lit)} من ${displayDigits(sky!.lights.length)}',
      lineKey: const Key('hifz_tile_count'),
    );
  }
}
