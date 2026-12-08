import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/course_level.dart';
import '../../domain/course_session.dart';
import '../../domain/lesson.dart';
import '../../domain/skills.dart';
import '../home/sections.dart';
import 'certificate.dart';
import 'report_problem.dart';
import 'trial_summary_button.dart';

const _weekdays = [
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد'
];

class ChildReport {
  const ChildReport({
    required this.child,
    required this.days,
    required this.bySection,
    required this.recent,
    required this.badges,
    this.course,
    this.askAbout,
    this.unitsDone = const [],
    this.levelsDone = const [],
    this.recentIds = const [],
    this.skills = const [],
  });

  final Child child;

  /// المستويات اللي خلّص كل حصصها (لشهادة إتمام المستوى).
  final List<CourseLevel> levelsDone;

  /// (اليوم، الدقائق) لآخر 7 أيام.
  final List<(DateTime, int)> days;

  /// اسم القسم ← عدد الدروس المكتملة فيه.
  final Map<String, int> bySection;

  /// (عنوان الدرس، وقت الإتمام) الأحدث أولًا، بحد أقصى 5.
  final List<(String, DateTime?)> recent;
  final List<BadgeDef> badges;

  /// تقدّمه في منهج السنة (null = لا منهج لفئته).
  final ({int completed, int total, CourseSession? current})? course;

  /// سؤال من آخر درس أتمّه ليسأله ولي الأمر لطفله، مع إجابته:
  /// يحوّل التعلّم إلى حديث في البيت، ويشعر الطفل أن أحدًا يهتم.
  final ({String question, String answer, String lesson})? askAbout;

  /// وحدات المنهج المكتملة: لكل منها شهادة يشاركها ولي الأمر.
  final List<String> unitsDone;

  /// معرّفات «آخر الدروس» بنفس ترتيبها، لزر «أبلغ عن خطأ».
  final List<String> recentIds;

  /// خريطة المهارات: تقدّمه في كل قسم من أقسام فئته.
  final List<SkillStat> skills;

  int get weekMinutes => days.fold(0, (s, d) => s + d.$2);
}

final childReportProvider =
    FutureProvider.autoDispose.family<ChildReport, int>((ref, id) async {
  final child = await ref.watch(childRepositoryProvider).byId(id);
  if (child == null) throw StateError('الطفل غير موجود');
  final usage = await ref.watch(usageRepositoryProvider).lastDays(id, 7);
  final done = await ref.watch(progressRepositoryProvider).completed(id);
  final lessons = ref.watch(lessonRepositoryProvider);
  final bySection = <String, int>{};
  final recent = <(String, DateTime?)>[];
  final recentIds = <String>[];
  final doneBySectionId = <String, int>{};
  ({String question, String answer, String lesson})? askAbout;
  for (final (lessonId, at) in done) {
    try {
      final l = await lessons.byId(lessonId);
      askAbout ??= askAboutFrom(l);
      if (l.section != null) {
        doneBySectionId[l.section!] = (doneBySectionId[l.section!] ?? 0) + 1;
      }
      final name = findSection(l.section ?? '')?.title ?? 'أخرى';
      bySection[name] = (bySection[name] ?? 0) + 1;
      if (recent.length < 5) {
        recent.add((l.title, at));
        recentIds.add(lessonId);
      }
    } catch (_) {/* درس لم يعد موجودًا */}
  }
  final badges = [
    for (final b in await ref.watch(badgeRepositoryProvider).earned(id))
      if (badgeById(b) != null) badgeById(b)!
  ];
  final sessions = await ref.watch(sessionRepositoryProvider).forChild(child);
  final course = sessions.isEmpty
      ? null
      : courseProgress(sessions, {for (final (id, _) in done) id});
  final band = child.band();
  final skills = <SkillStat>[
    for (final sec in band == AgeBand.buraem ? toddlerTiles : appSections)
      if (!sec.soon)
        SkillStat(
          id: sec.id,
          title: sec.title,
          done: doneBySectionId[sec.id] ?? 0,
          total: (await lessons.bySection(sec.id, band)).length,
        ),
  ];
  return ChildReport(
    child: child,
    skills: skills,
    course: course,
    askAbout: askAbout,
    recentIds: recentIds,
    unitsDone: _unitsDone(sessions, {for (final (id, _) in done) id}),
    levelsDone: [
      for (final l in CourseLevel.values)
        if (await ref.watch(sessionRepositoryProvider).forLevel(l)
            case final all when all.isNotEmpty)
          if (all.every((x) => x.isDone({for (final (id, _) in done) id}))) l
    ],
    days: [for (final (d, s) in usage) (d, s ~/ 60)],
    bySection: bySection,
    recent: recent,
    badges: badges,
  );
});

/// تقرير الأسبوع لولي الأمر: بلا درجات ولا مقارنة بأطفال آخرين.
class ChildReportScreen extends ConsumerWidget {
  const ChildReportScreen({super.key, required this.childId});

  final int childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(childReportProvider(childId));
    return Scaffold(
      appBar: AppBar(title: const Text('تقرير الأسبوع')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('تعذّر تحميل التقرير')),
        data: (r) => _body(context, ref, r),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, ChildReport r) {
    final t = Theme.of(context).textTheme;
    final maxMin = r.days.fold(1, (m, d) => d.$2 > m ? d.$2 : m);
    final hasCheck = r.child.band() != AgeBand.buraem;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('${r.child.avatarEmoji} ${r.child.nickname}',
            style: t.headlineSmall),
        const SizedBox(height: 16),
        Text('وقت الاستخدام: ${displayDigits(r.weekMinutes)} دقيقة هذا الأسبوع',
            style: t.titleMedium),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (d, m) in r.days)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(displayDigits(m), style: t.labelSmall),
                      const SizedBox(height: 2),
                      Container(
                        height: 90 * m / maxMin + 2,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        child:
                            Text(_weekdays[d.weekday - 1], style: t.labelSmall),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (r.course != null) ...[
          const Divider(height: 32),
          Text('منهج السنة', style: t.titleMedium),
          Text('المستوى: ${r.child.course().label}',
              key: const Key('report_course_level')),
          const SizedBox(height: 8),
          Text(
            'أنهى ${displayDigits(r.course!.completed)} من ${displayDigits(r.course!.total)} حصة',
            key: const Key('report_course_progress'),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: r.course!.total == 0
                  ? 0
                  : r.course!.completed / r.course!.total,
              minHeight: 8,
              backgroundColor: const Color(0xFFEBDDBE),
              color: AppColors.leaf,
            ),
          ),
          if (r.course!.current != null &&
              r.course!.completed < r.course!.total) ...[
            const SizedBox(height: 8),
            Text(
              'الحصة الحالية: ${displayDigits(r.course!.current!.n)} • ${r.course!.current!.unitTitle}',
              style: t.bodySmall,
            ),
          ],
        ],
        if (r.askAbout != null) ...[
          const Divider(height: 32),
          Text('اسأل ${r.child.nickname} اليوم', style: t.titleMedium),
          const SizedBox(height: 8),
          Container(
            key: const Key('ask_about'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('من درس «${r.askAbout!.lesson}»', style: t.bodySmall),
                const SizedBox(height: 6),
                Text(r.askAbout!.question, style: t.titleSmall),
                const SizedBox(height: 6),
                Text('الإجابة: ${r.askAbout!.answer}', style: t.bodyMedium),
              ],
            ),
          ),
        ],
        const Divider(height: 32),
        Text('خريطة المهارات', style: t.titleMedium),
        const SizedBox(height: 4),
        Text(
            'تقدّمه في كل قسم من أقسام سنّه. المهارة الأضعف يقترحها التطبيق أولًا.',
            style: t.bodySmall),
        const SizedBox(height: 10),
        if (r.skills.isEmpty)
          for (final e in r.bySection.entries)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(e.key),
              trailing: Text('${displayDigits(e.value)} درس'),
            )
        else
          for (final sk in r.skills.where((x) => x.total > 0))
            _SkillRow(
                skill: sk,
                weakest: weakestSkill(r.skills)?.id == sk.id &&
                    r.skills.any((x) => x.done > 0)),
        const Divider(height: 32),
        Text('نصيحة الأسبوع', style: t.titleMedium),
        const SizedBox(height: 8),
        Container(
          key: const Key('weekly_tip'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6EC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('💡', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(weeklyTip(r.child.band(), reportNow()),
                    style: t.bodyMedium?.copyWith(height: 1.6)),
              ),
            ],
          ),
        ),
        if (r.recent.isNotEmpty) ...[
          const Divider(height: 32),
          Text('آخر الدروس', style: t.titleMedium),
          for (final (i, (title, at)) in r.recent.indexed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.star_rounded, color: AppColors.gold),
              title: Text(title),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (at != null)
                    Text('${displayDigits(at.day)}/${displayDigits(at.month)}'),
                  if (i < r.recentIds.length)
                    IconButton(
                      key: Key('report_problem_$i'),
                      tooltip: 'أبلغ عن خطأ في هذا الدرس',
                      icon: const Icon(Icons.outlined_flag),
                      onPressed: () => showReportProblem(context,
                          lessonId: r.recentIds[i], lessonTitle: title),
                    ),
                ],
              ),
            ),
        ],
        if (r.unitsDone.isNotEmpty || r.levelsDone.isNotEmpty) ...[
          const Divider(height: 32),
          Text('الشهادات', style: t.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final l in r.levelsDone)
              ActionChip(
                key: Key('level_certificate_${l.key}'),
                avatar: const Text('🎓'),
                label: Text('مستوى ${l.label}'),
                onPressed: () => showCertificate(context,
                    nickname: r.child.nickname,
                    unitTitle: l.label,
                    bandLabel: l.band.label,
                    isLevel: true),
              ),
            for (final u in r.unitsDone)
              ActionChip(
                key: Key('certificate_$u'),
                avatar: const Text('🏅'),
                label: Text(u),
                onPressed: () => showCertificate(context,
                    nickname: r.child.nickname,
                    unitTitle: u,
                    bandLabel: r.child.band().label),
              ),
          ]),
        ],
        if (r.badges.isNotEmpty) ...[
          const Divider(height: 32),
          Text('الشارات', style: t.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 12, children: [
            for (final b in r.badges)
              Chip(label: Text('${b.emoji} ${b.title}')),
          ]),
        ],
        if (hasCheck) ...[
          const Divider(height: 32),
          OutlinedButton.icon(
            key: const Key('retake_check'),
            onPressed: () {
              ref.read(selectedChildIdProvider.notifier).state = r.child.id;
              context.push('/onboarding/check?return=/parent/dashboard');
            },
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة اختبار المستوى'),
          ),
        ],
        const Divider(height: 32),
        Text('التجربة المقفولة', style: t.titleMedium),
        const SizedBox(height: 4),
        Text(
            'لو أنتم من أسر التجربة: ابعتوا الملخص ده لفريق براق كل أسبوع. '
            'مفيهوش اسم الطفل ولا أي بيانات شخصية.',
            style: t.bodySmall),
        const SizedBox(height: 8),
        TrialSummaryButton(childId: r.child.id),
      ],
    );
  }
}

/// يتيح تثبيت التاريخ في الاختبارات (لنصيحة الأسبوع).
DateTime Function() reportNow = DateTime.now;

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.skill, required this.weakest});

  final SkillStat skill;
  final bool weakest;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      key: Key('skill_${skill.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(skill.title, style: t.titleSmall)),
              if (weakest)
                Container(
                  key: const Key('skill_focus'),
                  margin: const EdgeInsetsDirectional.only(end: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE9C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('نركّز عليها', style: t.labelSmall),
                ),
              Text(
                  '${skillLevelLabel(skill)} (${displayDigits(skill.done)} من ${displayDigits(skill.total)})',
                  style: t.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: skill.ratio,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: const Color(0xFFEDE7DA),
            color: skill.finished ? AppColors.leaf : AppColors.gold,
          ),
        ],
      ),
    );
  }
}

/// أول سؤال اختيار في الدرس بصيغة يسألها ولي الأمر (null = لا يوجد).
({String question, String answer, String lesson})? askAboutFrom(Lesson l) {
  for (final st in l.steps) {
    if (st.type != StepType.choose || st.question == null) continue;
    final answer = st.optionLabels.isNotEmpty
        ? st.optionLabels[st.answer]
        : st.options[st.answer];
    var q = st.question!.replaceAll('___', '…').trim();
    // الرمز يُضاف حين يكون حرفًا أو كلمة (مثل «ب»)، لا حين يكون صورة زخرفية.
    final p = st.prompt?.trim() ?? '';
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(p)) q = '$p — $q';
    return (question: q, answer: answer, lesson: l.title);
  }
  return null;
}

List<String> _unitsDone(List<CourseSession> all, Set<String> done) {
  final ok = <int, bool>{}, names = <int, String>{};
  for (final s in all) {
    ok[s.unit] = (ok[s.unit] ?? true) && s.isDone(done);
    names[s.unit] = s.unitTitle;
  }
  return [
    for (final e in ok.entries)
      if (e.value) names[e.key]!
  ];
}
