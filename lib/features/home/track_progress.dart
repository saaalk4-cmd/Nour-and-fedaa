import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/skills.dart';
import 'sections.dart';

/// ما أتمّه الطفل من دروس كل قسم في فئته الآن. لا يُحسب درس أوقفه فريق براق، ولا
/// درس من فئة أصغر أتمّه قبل أن يكبر.
Future<Map<String, SkillStat>> sectionStats(Ref ref, Child child) async {
  final sections =
      await ref.watch(lessonRepositoryProvider).idsBySection(child.band());
  final paused = ref.watch(pausedLessonsProvider);
  final done = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  return {
    for (final MapEntry(key: id, value: all) in sections.entries)
      if (all.difference(paused) case final lessons)
        id: SkillStat(
          id: id,
          title: findSection(id)?.title ?? id,
          done: lessons.intersection(done).length,
          total: lessons.length,
        ),
  };
}

/// «مساراتي» في رئيسية المراهقين: كل قسم، ومعه الأقسام التي تُفتح من داخله.
/// تتحدّث وحدها بعد كل درس (يتغيّر الطفل المختار).
final trackProgressProvider =
    FutureProvider.autoDispose<Map<String, SkillStat>>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return const {};
  final stats = await sectionStats(ref, child);
  SkillStat whole(AppSection s) {
    final parts = [
      for (final id in [s.id, for (final sub in subSectionsOf(s.id)) sub.id])
        if (stats[id] case final part?) part
    ];
    return SkillStat(
      id: s.id,
      title: s.title,
      done: parts.fold(0, (sum, p) => sum + p.done),
      total: parts.fold(0, (sum, p) => sum + p.total),
    );
  }

  return {for (final s in appSections) s.id: whole(s)};
});
