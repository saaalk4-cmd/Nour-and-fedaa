import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/lesson.dart';
import '../../domain/level_check.dart';
import '../../domain/skills.dart';
import 'sections.dart';

/// ترتيب الأقسام عند تساوي الإنجاز في اختيار «الدرس التالي».
const nextLessonSectionOrder = [
  SectionIds.arabic,
  SectionIds.prayer,
  SectionIds.aqeedah,
  SectionIds.quran,
  SectionIds.akhlaq,
  SectionIds.adhkar,
];

class NextLesson {
  const NextLesson({this.lesson, required this.done, required this.total});

  /// أول درس لم يُكمَل بعد (null = أكمل كل المتاح).
  final Lesson? lesson;
  final int done;
  final int total;

  double get fraction => total == 0 ? 0 : done / total;

  /// أوقف ولي الأمر الأقسام كلها: لا درس يُعرض.
  bool get nothing => total == 0;
}

/// الدرس التالي للطفل المختار في فئته، متجاوزًا الأقسام التي أوقفها ولي الأمر.
/// يختار من المهارة الأضعف (أقل نسبة إنجاز) ليتوازن التعلّم بين المهارات. وما
/// يُفتح من داخل القسم (التجويد من «قرآني») يأتي بعد دروس القسم نفسه.
final nextLessonProvider = FutureProvider.autoDispose<NextLesson>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return const NextLesson(done: 0, total: 0);
  final enabled = await ref.watch(activeSectionStatesProvider.future);
  final paused = ref.watch(pausedLessonsProvider);
  final lessons = ref.watch(lessonRepositoryProvider);
  final completed = {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  };
  final placement = await ref.watch(placementRepositoryProvider).of(child.id);
  final pendingBy = <String, List<Lesson>>{};
  final stats = <SkillStat>[];
  var done = 0, total = 0;
  for (final section in nextLessonSectionOrder) {
    if (enabled[section] == false) continue;
    var pending = <Lesson>[];
    var sDone = 0, sTotal = 0;
    for (final part in [
      section,
      for (final sub in subSectionsOf(section)) sub.id
    ]) {
      final left = <Lesson>[];
      for (final l in await lessons.bySection(part, child.band())) {
        if (paused.contains(l.id)) continue;
        sTotal++;
        if (completed.contains(l.id)) {
          sDone++;
        } else {
          left.add(l);
        }
      }
      if (pending.isEmpty) pending = left;
    }
    done += sDone;
    total += sTotal;
    pendingBy[section] = pending;
    stats.add(
        SkillStat(id: section, title: section, done: sDone, total: sTotal));
  }
  final weakest = weakestSkill(stats);
  final next = weakest == null
      ? null
      : pickByPlacement(pendingBy[weakest.id]!, placement);
  return NextLesson(lesson: next, done: done, total: total);
});

/// من دروس القسم غير المكتملة، حسب اختبار المستوى: أول درس بمستوى الطفل أو بعده،
/// وليس سورة يحفظها. وما ليس فيه مستواه (الصلاة مستويان) يبدأ بأصعب ما فيه.
Lesson pickByPlacement(List<Lesson> pending, Placement placement) {
  bool known(Lesson l) =>
      l.placementTrack == 'quran' &&
      l.surahs.isNotEmpty &&
      placement.surahs.containsAll(l.surahs);
  final fresh = [
    for (final l in pending)
      if (!known(l)) l
  ];
  final from = fresh.isEmpty ? pending : fresh;
  final top = from.map((l) => l.level).reduce(max);
  final start = fresh.isEmpty
      ? top
      : min(top, placement.start(from.first.placementTrack, from.first.band));
  return from.firstWhere((l) => l.level >= start);
}

/// يفتح الدرس التالي. فإن اكتمل كل شيء فأول قسم لم يوقفه ولي الأمر، وإن أوقفها
/// كلها فخريطة الحصص.
Future<void> openNextLesson(BuildContext context, WidgetRef ref) async {
  final next = await ref.read(nextLessonProvider.future);
  final enabled = await ref.read(activeSectionStatesProvider.future);
  if (!context.mounted) return;
  final section =
      nextLessonSectionOrder.where((id) => enabled[id] ?? true).firstOrNull;
  await context.push(next.lesson != null
      ? '/lesson/${next.lesson!.id}'
      : section != null
          ? '/section/$section'
          : '/course');
  ref.invalidate(nextLessonProvider);
}
