import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/night_tile.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/listening.dart';
import 'moon.dart';

/// ما في «ركن الاستماع» للطفل المختار، أو null إن لم يكن فيه ما يُسمع.
ListeningShelf? watchListeningShelf(WidgetRef ref) {
  final child = ref.watch(selectedChildProvider).valueOrNull;
  final shelf = child == null
      ? null
      : ref.watch(listeningShelfProvider(child.id)).valueOrNull;
  return shelf?.first == null ? null : shelf;
}

/// باب «ركن الاستماع»: قمر في سماء الليل، وما وراءه. والبراعم يرون القمر وحده.
class ListeningTile extends ConsumerWidget {
  const ListeningTile({super.key, this.margin = EdgeInsets.zero});

  final EdgeInsets margin;

  static const _key = Key('open_listening');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shelf = watchListeningShelf(ref);
    if (shelf == null) return const SizedBox.shrink();
    void open() => context.push('/listen');
    if (ref.watch(selectedChildProvider).valueOrNull?.band() ==
        AgeBand.buraem) {
      return Padding(
        padding: margin,
        child: Semantics(
          container: true,
          button: true,
          label: 'ركن الاستماع',
          child: Bouncy(
            child: GestureDetector(
              key: _key,
              behavior: HitTestBehavior.opaque,
              onTap: open,
              child: const _MoonPicture(size: 104),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: margin,
      child: NightTile(
        tapKey: _key,
        color: const Color(0xFF3B2F72),
        picture: const _MoonPicture(size: 62),
        title: 'ركن الاستماع',
        line: shelf.surahs.isEmpty
            ? 'قصص قبل النوم'
            : shelf.stories.isEmpty
                ? 'تلاوة هادئة قبل النوم'
                : 'سور وقصص قبل النوم',
        onTap: open,
      ),
    );
  }
}

class _MoonPicture extends StatelessWidget {
  const _MoonPicture({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: const MoonPainter(),
          child: Icon(Icons.headphones_rounded,
              color: AppColors.navy, size: size * 0.5),
        ),
      );
}
