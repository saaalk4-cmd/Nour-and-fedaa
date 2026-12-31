import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/day_watch.dart';
import '../../core/widgets/first_sight.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import 'graduation_screen.dart';
import 'home_data.dart';
import 'kids_home.dart';
import 'time_up_screen.dart';
import 'teen_home.dart';
import 'toddler_home.dart';
import 'tween_home.dart';

/// الرئيسية: تختار الواجهة حسب فئة الطفل العمرية.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    // التحية والسماء وما يُقترح مع اليوم ووقته.
    final part = ref.watch(momentProvider).part;
    ref.watch(familySyncProvider);
    ref.watch(reminderBootProvider);
    ref.watch(reportsBootProvider);
    ref.watch(contentPauseBootProvider);
    ref.watch(offlinePrefetchProvider);
    final states = ref.watch(activeSectionStatesProvider).valueOrNull ??
        const <String, bool>{};

    return child.when(
      loading: () => const Unfinished(
          child: Scaffold(body: Center(child: CircularProgressIndicator()))),
      error: (_, __) => const Scaffold(body: NotRead()),
      data: (c) {
        if (c == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) context.go('/');
          });
          return const Scaffold(body: SizedBox.shrink());
        }
        if (ref.watch(limitReachedProvider)) return const TimeUpScreen();
        final grad =
            ref.watch(graduationProvider((c.id, c.band()))).valueOrNull;
        if (grad != null && !ref.watch(graduationSeenProvider).contains(c.id)) {
          return GraduationScreen(child: c, band: grad);
        }
        return WhenReady(
          key: ValueKey((c.id, c.band())),
          data: homeData(c, evening: part.dark),
          waiting: homeForBand(c, states, ready: false),
          child: homeForBand(c, states),
        );
      },
    );
  }
}

/// تُستخدم أيضًا في الاختبارات. [ready]: وصلت بيانات البطاقات، وقبلها لا يظهر إلا
/// التحية.
Widget homeForBand(Child c, Map<String, bool> enabled, {bool ready = true}) {
  switch (c.band()) {
    case AgeBand.buraem:
      return ToddlerHome(child: c, ready: ready);
    case AgeBand.atfal:
      return KidsHome(child: c, enabled: enabled, ready: ready);
    case AgeBand.nashia:
      return TweenHome(child: c, enabled: enabled, ready: ready);
    case AgeBand.murahiqun:
      return TeenHome(child: c, enabled: enabled, ready: ready);
  }
}
