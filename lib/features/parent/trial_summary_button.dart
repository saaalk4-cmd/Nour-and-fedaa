import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/widgets/said.dart';
import '../../data/providers.dart';
import '../../domain/course_level.dart';
import '../../domain/course_session.dart';
import '../../domain/trial_summary.dart';

final trialSummaryProvider = screenDataFor<TrialSummary, int>((ref, id) async {
  ref.eachNews();
  final child = await ref.watch(childRepositoryProvider).byId(id);
  if (child == null) throw StateError('الطفل غير موجود');
  final progress = ref.watch(progressRepositoryProvider);
  final sessions = ref.watch(sessionRepositoryProvider);
  final level = child.course();
  final courses = <CourseSession>[
    for (final l in CourseLevel.values)
      if (l.index <= level.index) ...await sessions.forLevel(l),
  ];
  return computeTrialSummary(
    level: level,
    done: {for (final (lesson, at) in await progress.completed(id)) lesson: at},
    mistakes: await progress.mistakes(id),
    usage: await ref.watch(usageRepositoryProvider).lastDays(id, 30),
    courses: courses,
    now: DateTime.now(),
  );
});

/// زرار «ملخص التجربة» في تقرير الأهل: ولي الأمر هو اللي يشارك الأرقام بنفسه،
/// ومفيش أي حاجة بتطلع من الجهاز لوحدها.
class TrialSummaryButton extends ConsumerWidget {
  const TrialSummaryButton({super.key, required this.childId});

  final int childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      key: const Key('trial_summary_share'),
      icon: const Icon(Icons.ios_share),
      label: const Text('مشاركة ملخص التجربة'),
      onPressed: () async {
        final app = ref.app;
        if (await isWithTheChild(app)) {
          if (context.mounted) {
            say(ScaffoldMessenger.of(context), takeItBackFirst);
          }
          return;
        }
        try {
          final s = await app.read(trialSummaryProvider(childId).future);
          final version = await app.read(appVersionProvider.future);
          await SharePlus.instance
              .share(ShareParams(text: s.toText(version: version)));
        } catch (_) {
          if (context.mounted) {
            say(ScaffoldMessenger.of(context),
                'تعذّرت المشاركة، حاول مرة أخرى');
          }
        }
      },
    );
  }
}
