import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/name_chip.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/stars_won.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/balloon_game.dart';
import '../../domain/coloring.dart';
import '../../domain/course_level.dart';
import '../../domain/course_session.dart';
import '../../domain/game_report.dart';
import '../../domain/hifz_sky.dart';
import '../../domain/lesson.dart';
import '../../domain/letter_trace.dart';
import '../../domain/prayer_log.dart';
import '../../domain/sentence_builder.dart';
import '../../domain/skills.dart';
import '../../domain/story.dart';
import '../../domain/story_shelf.dart';
import '../../domain/word_builder.dart';
import '../../domain/word_search.dart';
import '../coloring/coloring_screens.dart' show PageArt, regionMapProvider;
import '../hifz/lantern.dart' show hifzGreen;
import '../home/prayer_card.dart';
import '../home/sections.dart';
import '../home/track_progress.dart';
import '../qaida/qaida_screens.dart' show qaidaKey;
import 'certificate.dart';
import 'child_art.dart';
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
    this.storiesRead = const [],
    this.storiesTotal = 0,
    this.games = const [],
    this.art = const [],
    this.hifz,
  });

  final Child child;

  /// المستويات التي أتمّ حصصها كلها، ويوم أتمّ آخر درس فيها: تاريخ الشهادة.
  final List<(CourseLevel, DateTime?)> levelsDone;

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

  /// وحدات المنهج المكتملة: لكل منها شهادة يشاركها ولي الأمر، بتاريخ آخر درس.
  final List<(String, DateTime?)> unitsDone;

  /// معرّفات «آخر الدروس» بنفس ترتيبها، لزر «أبلغ عن خطأ».
  final List<String> recentIds;

  /// خريطة المهارات: تقدّمه في كل قسم من أقسام فئته.
  final List<SkillStat> skills;

  /// القصص المصوّرة التي أتمّها من قصص فئته، الأحدث آخرًا، ومن كم قصة.
  final List<Story> storiesRead;
  final int storiesTotal;

  /// ألعاب العربية التي تظهر له في فئته، وأفضل نجومه في كل مستوى.
  final List<GameStat> games;

  /// صفحات كتاب التلوين التي أتمّها، بألوانها الآن: يشاركها ولي الأمر.
  final List<(ColoringPage, Map<int, int>)> art;

  /// حفظ الفاتحة وجزء عمّ: أيام التدريب وأختام ولي الأمر.
  final HifzSky? hifz;

  int get weekMinutes => days.fold(0, (s, d) => s + d.$2);
}

final childReportProvider = screenDataFor<ChildReport, int>((ref, id) async {
  ref.eachNews();
  final child = await ref.watch(childRepositoryProvider).byId(id);
  if (child == null) throw StateError('الطفل غير موجود');
  final usage = await ref.watch(usageRepositoryProvider).lastDays(id, 7);
  final done = await ref.watch(progressRepositoryProvider).completed(id);
  final doneOn = {for (final (lesson, on) in done) lesson: on};
  final lessons = ref.watch(lessonRepositoryProvider);
  final bySection = <String, int>{};
  final recent = <(String, DateTime?)>[];
  final recentIds = <String>[];
  ({String question, String answer, String lesson})? askAbout;
  for (final (lessonId, at) in done) {
    try {
      final l = await lessons.byId(lessonId);
      askAbout ??= askAboutFrom(l);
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
  final course =
      sessions.isEmpty ? null : courseProgress(sessions, doneOn.keys.toSet());
  final band = child.band();
  final stats = await sectionStats(ref, child);
  final skills = <SkillStat>[
    // الأقسام الفرعية (أحكام التجويد) لا تظهر حتى توجد دروسها (total > 0).
    for (final sec in band == AgeBand.buraem
        ? toddlerTiles
        : [...appSections, ...subSections])
      if (!sec.soon)
        stats[sec.id] ??
            SkillStat(id: sec.id, title: sec.title, done: 0, total: 0),
  ];
  final stories = [
    for (final s in await ref.watch(storyRepositoryProvider).all())
      if (s.visibleFor(band)) s,
  ];
  final settings = ref.watch(settingsRepositoryProvider);
  final shelf = StoryShelf.decode(await settings.read(StoryShelf.key(id)));
  final games = arabicGameStats(
    band,
    trace: await settings.read(TraceBook.key(id)),
    balloons: await settings.read(BalloonBook.key(id)),
    words: await settings.read(WordBook.key(id)),
    sentences: await settings.read(SentenceBook.key(id)),
    wordSearch: await settings.read(WordSearchBook.key(id)),
    qaida: await settings.read(qaidaKey(id)),
  );
  final book = ColoringBook.decode(await settings.read(ColoringBook.key(id)));
  return ChildReport(
    child: child,
    skills: skills,
    games: games,
    art: [
      for (final p in coloringPages)
        // ما مسحه ليلوّنه من جديد ليس لوحة بعد.
        if (book.page(p.id) case PageFills(done: true, :final fills)
            when fills.isNotEmpty)
          (p, fills),
    ],
    hifz: await ref.watch(hifzSkyProvider(id).future),
    storiesTotal: stories.length,
    storiesRead: [
      for (final sid in shelf.done) ...stories.where((s) => s.id == sid),
    ],
    course: course,
    askAbout: askAbout,
    recentIds: recentIds,
    unitsDone: _unitsDone(sessions, doneOn),
    levelsDone: [
      for (final l in CourseLevel.values)
        if (await ref.watch(sessionRepositoryProvider).forLevel(l)
            case final all when all.isNotEmpty)
          if (all.every((x) => x.isDone(doneOn.keys.toSet())))
            (l, _finishedOn(all, doneOn)),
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
      backgroundColor: const Color(0xFFF6F1E7),
      appBar: AppBar(
          backgroundColor: const Color(0xFFF6F1E7),
          title: const Text('تقرير الأسبوع')),
      body: async.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(forParents: true),
        // بطاقة الصلوات واللوحات تأتي مع باقي البطاقات.
        data: (r) => WhenReady(
          data: [
            if (r.child.ageYears() >= prayerTrackerMinAge)
              prayerLogProvider(childId),
            for (final (page, _) in r.art) regionMapProvider(page.id),
          ],
          child: _body(context, ref, r),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, ChildReport r) {
    final t = Theme.of(context).textTheme;
    final hasCheck = r.child.band() != AgeBand.buraem;
    final activeDays = r.days.where((d) => d.$2 > 0).length;
    return ListView(
      padding:
          const EdgeInsets.fromLTRB(16, 4, 16, 32).clearOfSystemBar(context),
      children: [
        _Header(
          emoji: r.child.avatarEmoji,
          name: r.child.nickname,
          band: r.child.band().label,
          stats: [
            ('⏱️', displayDigits(r.weekMinutes), 'دقائق'),
            ('📅', displayDigits(activeDays), 'أيام نشاط'),
            ('🏅', displayDigits(r.badges.length), 'شارات'),
          ],
        ),
        _Card(
          emoji: '📊',
          title: 'وقت الاستخدام: ${minuteCount(r.weekMinutes)} هذا الأسبوع',
          child: _WeekChart(r.days),
        ),
        if (r.course != null)
          _Card(
            emoji: '🗺️',
            title: 'منهج السنة',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('المستوى: ${r.child.course().label}',
                    key: const Key('report_course_level'), style: t.bodyMedium),
                const SizedBox(height: 4),
                Text(
                  'الحصص المكتملة: ${displayDigits(r.course!.completed)} من ${displayDigits(r.course!.total)}',
                  key: const Key('report_course_progress'),
                  style: t.titleMedium,
                ),
                const SizedBox(height: 10),
                GlossyBar(
                  value: r.course!.total == 0
                      ? 0
                      : r.course!.completed / r.course!.total,
                  height: 16,
                  color: AppColors.leaf,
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
            ),
          ),
        if (r.hifz != null) _hifzCard(context, ref, t, r),
        PrayerReportCard(child: r.child),
        if (r.askAbout != null)
          _Card(
            emoji: '💬',
            title: 'اسأل ${r.child.nickname} اليوم',
            color: const Color(0xFFFFF4DE),
            child: Container(
              key: const Key('ask_about'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('من درس «${r.askAbout!.lesson}»', style: t.bodySmall),
                  const SizedBox(height: 6),
                  Text(r.askAbout!.question, style: t.titleSmall),
                  const SizedBox(height: 6),
                  // الرمز صورة، فيقول قارئ الشاشة اسمه مع الجملة.
                  Semantics(
                    label: 'الإجابة: ${r.askAbout!.answer}',
                    excludeSemantics: true,
                    child: EmojiText('الإجابة: ${r.askAbout!.answer}',
                        style: t.bodyMedium),
                  ),
                ],
              ),
            ),
          ),
        _Card(
          emoji: '🧩',
          title: 'خريطة المهارات',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'التقدّم في أقسام هذا السن. والمهارة الأضعف يقترحها التطبيق أولًا.',
                  style: t.bodySmall),
              const SizedBox(height: 10),
              if (r.skills.isEmpty)
                for (final e in r.bySection.entries)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.key),
                    trailing: Text(lessonCount(e.value)),
                  )
              else
                for (final sk in r.skills.where((x) => x.total > 0))
                  _SkillRow(
                      skill: sk,
                      weakest: weakestSkill(r.skills)?.id == sk.id &&
                          r.skills.any((x) => x.done > 0)),
            ],
          ),
        ),
        if (r.storiesTotal > 0) _storiesCard(t, r),
        if (r.games.isNotEmpty) _gamesCard(t, r),
        if (r.art.isNotEmpty) _artCard(context, t, r),
        _Card(
          emoji: '💡',
          title: 'نصيحة الأسبوع',
          color: const Color(0xFFEAF6E6),
          child: Text(weeklyTip(r.child.band(), reportNow()),
              key: const Key('weekly_tip'),
              style: t.bodyMedium?.copyWith(height: 1.7)),
        ),
        if (r.recent.isNotEmpty)
          _Card(
            emoji: '📚',
            title: 'آخر الدروس',
            child: Column(children: [
              for (final (i, (title, at)) in r.recent.indexed)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon3D('star', size: 24),
                  title: Text(title),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (at != null)
                        Text(
                            '${displayDigits(at.day)}/${displayDigits(at.month)}'),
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
            ]),
          ),
        if (r.unitsDone.isNotEmpty || r.levelsDone.isNotEmpty)
          _Card(
            emoji: '🎓',
            title: 'الشهادات',
            child: ChipWrap(children: [
              for (final (l, on) in r.levelsDone)
                NameChip('مستوى ${l.label}',
                    key: Key('level_certificate_${l.key}'),
                    emoji: '🎓',
                    onTap: () => showCertificate(context,
                        nickname: r.child.nickname,
                        unitTitle: l.label,
                        bandLabel: l.band.genitive,
                        date: on,
                        kind: CertificateKind.level)),
              for (final (u, on) in r.unitsDone)
                NameChip(u,
                    key: Key('certificate_$u'),
                    emoji: '🏅',
                    onTap: () => showCertificate(context,
                        nickname: r.child.nickname,
                        unitTitle: u,
                        date: on,
                        bandLabel: r.child.band().genitive)),
            ]),
          ),
        if (r.badges.isNotEmpty)
          _Card(
            emoji: '🏆',
            title: 'الشارات',
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (final b in r.badges)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4DE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.gold, width: 1.5),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    EmojiOrText(b.emoji, size: 20),
                    const SizedBox(width: 6),
                    Text(b.title, style: t.labelLarge),
                  ]),
                ),
            ]),
          ),
        if (hasCheck) ...[
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('retake_check'),
            onPressed: () {
              ref.read(selectedChildIdProvider.notifier).state = r.child.id;
              // الهاتف الآن بيد الطفل، فتحت الاختبار رئيسيته لا صفحات الأهل.
              context.go('/home');
              context.push('/onboarding/check?return=/home');
            },
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة اختبار المستوى'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 12),
            child: Text('أعطِ الهاتف لطفلك ليجيب بنفسه، ثم تُفتح له رئيسيته.',
                textAlign: TextAlign.center, style: t.bodySmall),
          ),
        ],
        _Card(
          emoji: '🧪',
          title: 'التجربة المغلقة',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  'إن كنتم من أسر التجربة فأرسلوا هذا الملخص إلى فريق براق كل '
                  'أسبوع. ليس فيه اسم الطفل ولا أي بيانات شخصية.',
                  style: t.bodySmall),
              const SizedBox(height: 8),
              TrialSummaryButton(childId: r.child.id),
            ],
          ),
        ),
      ],
    );
  }
}

/// رأس التقرير: صورة الطفل واسمه وأرقام الأسبوع على خلفية كحلي.
class _Header extends StatelessWidget {
  const _Header(
      {required this.emoji,
      required this.name,
      required this.band,
      required this.stats});

  final String emoji, name, band;
  final List<(String, String, String)> stats;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF26346B), AppColors.navy],
        ),
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.25),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          Row(children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
                border: Border.all(color: AppColors.gold, width: 2),
              ),
              child: EmojiOrText(emoji, size: 32),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: t.headlineSmall?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                  Text(band,
                      style: t.bodySmall?.copyWith(color: AppColors.gold)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 14),
          // المربعات الثلاثة بارتفاع واحد، ولو أخذ اسم أحدها سطرين.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (e, v, l) in stats)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(children: [
                        EmojiOrText(e, size: 22),
                        const SizedBox(height: 2),
                        Text(v,
                            style: t.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800)),
                        Text(l,
                            textAlign: TextAlign.center,
                            style:
                                t.labelSmall?.copyWith(color: Colors.white70)),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// دقائق كل يوم من الأسبوع: أعمدة تحتها أسماء الأيام، أو صفوف إن كبر الخط فضاق
/// العمود عن اسم يومه.
class _WeekChart extends StatelessWidget {
  const _WeekChart(this.days);

  final List<(DateTime, int)> days;

  /// طول عمود أكثر الأيام.
  static const _tallest = 95.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final most = days.fold(1, (m, d) => max(m, d.$2));
        final name = Theme.of(context).textTheme.labelSmall!;
        final number = name.copyWith(fontWeight: FontWeight.w800);
        final width = box.maxWidth / days.length;
        final columns = roomFor(context, _weekdays, name, width) >= nearFull;

        Widget bar(int i, Widget Function(double part) shape) =>
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: days[i].$2 / most),
              duration: Duration(milliseconds: 500 + 80 * i),
              curve: Curves.easeOutBack,
              builder: (_, part, __) => shape(part.clamp(0, 1.1)),
            );
        BoxDecoration paint(int i) => BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: LinearGradient(
                begin: columns
                    ? Alignment.topCenter
                    : AlignmentDirectional.centerEnd,
                end: columns
                    ? Alignment.bottomCenter
                    : AlignmentDirectional.centerStart,
                colors: i == days.length - 1
                    ? [const Color(0xFF8BD67A), AppColors.leaf]
                    : [const Color(0xFFF2CE8E), AppColors.gold],
              ),
            );

        if (columns) {
          final size = sizeToFit(context, _weekdays, name, width - 2);
          // أعلى عمود وهو يصعد (يتجاوز طوله قليلًا ثم يستقر)، وفوقه الرقم وتحته
          // الاسم.
          return SizedBox(
            height: _tallest * 1.1 +
                13 +
                textHeight(context, '0', number, width) +
                textHeight(context, 'الجمعة', name, width),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, (day, minutes)) in days.indexed)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(displayDigits(minutes), style: number),
                        const SizedBox(height: 2),
                        bar(
                            i,
                            (part) => Container(
                                height: _tallest * part + 4,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 5),
                                decoration: paint(i))),
                        const SizedBox(height: 6),
                        Text(_weekdays[day.weekday - 1],
                            style: name.copyWith(fontSize: size)),
                      ],
                    ),
                  ),
              ],
            ),
          );
        }
        final names = widestWord(context, _weekdays, name);
        final numbers = widestWord(
            context, [for (final d in days) displayDigits(d.$2)], number);
        return Column(children: [
          for (final (i, (day, minutes)) in days.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(
                    width: names + 2,
                    child: Text(_weekdays[day.weekday - 1], style: name)),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: bar(
                        i,
                        (part) => FractionallySizedBox(
                            widthFactor: (0.03 + 0.97 * part).clamp(0, 1),
                            child:
                                Container(height: 18, decoration: paint(i)))),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                    width: numbers + 2,
                    child: Text(displayDigits(minutes),
                        textAlign: TextAlign.end, style: number)),
              ]),
            ),
        ]);
      });
}

/// بطاقة قسم في التقرير: رمز وعنوان ثم المحتوى.
class _Card extends StatelessWidget {
  const _Card(
      {required this.emoji,
      required this.title,
      required this.child,
      this.color = Colors.white});

  final String emoji, title;
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            EmojiOrText(emoji, size: 22),
            const SizedBox(width: 8),
            Expanded(
                child: Text(title,
                    style:
                        t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// حفظ الفاتحة وجزء عمّ: ما خُتم وما يتدرّب عليه الآن، وباب «أختام الحفظ».
Widget _hifzCard(
    BuildContext context, WidgetRef ref, TextTheme t, ChildReport r) {
  final sky = r.hifz!;
  final toddler = r.child.band() == AgeBand.buraem;
  // الأقرب إلى الختم أولًا.
  final now = [
    for (final l in sky.lights)
      if (l.days > 0 && !l.sealed) l
  ]..sort((a, b) => b.days.compareTo(a.days));
  return _Card(
    emoji: '🌙',
    title:
        'الفاتحة وجزء عمّ: خُتمت ${displayDigits(sky.sealed)} من ${displayDigits(sky.lights.length)} سورة',
    child: Column(
      key: const Key('report_hifz'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlossyBar(
          value: sky.sealed / sky.lights.length,
          height: 16,
          color: hifzGreen,
        ),
        const SizedBox(height: 10),
        if (now.isNotEmpty)
          Text('التدريب الآن على: ${now.take(4).map((l) => l.name).join('، ')}',
              key: const Key('report_hifz_now'),
              style: t.titleSmall?.copyWith(height: 1.6)),
        Text(
            toddler
                ? 'اسمع السورة من طفلك غيبًا ثم ضع ختمها، فيجدها منوّرة في «سماء حفظي» حين يكبر.'
                : 'اسمع السورة من طفلك غيبًا ثم ضع ختمها، فيراه على فانوسها في «سماء حفظي».',
            style: t.bodyMedium?.copyWith(height: 1.6)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const Key('open_seals'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () async {
            await context.push('/parent/hifz/${r.child.id}');
            if (!context.mounted) return;
            ref.invalidate(childReportProvider(r.child.id));
          },
          icon: const Icon(Icons.verified_rounded, color: hifzGreen),
          label: const Text('أختام الحفظ وشهاداته'),
        ),
      ],
    ),
  );
}

/// لوحات كتاب التلوين: يلمس ولي الأمر واحدة فيراها كاملة ويرسلها للعائلة.
Widget _artCard(BuildContext context, TextTheme t, ChildReport r) => _Card(
      emoji: '🎨',
      title: 'كتاب التلوين: ${displayDigits(r.art.length)} '
          'من ${displayDigits(coloringPages.length)}',
      child: Column(
        key: const Key('report_art'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('المس لوحة لتراها كاملة وترسلها إلى العائلة.',
              style: t.bodySmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (page, fills) in r.art)
                Semantics(
                  button: true,
                  label: 'لوحة «${page.name}»',
                  excludeSemantics: true,
                  onTap: () => showArt(context,
                      page: page, fills: fills, nickname: r.child.nickname),
                  child: Tactile(
                    tapKey: Key('art_${page.id}'),
                    color: Colors.white,
                    gradient: false,
                    radius: 16,
                    depth: 4,
                    border: AppColors.gold,
                    padding: const EdgeInsets.all(3),
                    onTap: () => showArt(context,
                        page: page, fills: fills, nickname: r.child.nickname),
                    child: SizedBox.square(
                      dimension: 78,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: PageArt(page: page, fills: fills, stride: 4),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

/// القصص التي أتمّها (آخرها، وعدد ما قبلها)، وعبرة الأخيرة ليتحدّث عنها ولي
/// الأمر مع طفله.
Widget _storiesCard(TextTheme t, ChildReport r) {
  final read = r.storiesRead;
  final last = read.isEmpty ? null : read.last;
  // لا يُطوى أقل من ثلاث: مكانها مكان السطر الذي يقول إنها طُويت.
  final shown = read.length > 8 ? 6 : read.length;
  Widget chip(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF6E6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
  return _Card(
    emoji: '📖',
    title:
        'القصص المصوّرة: ${displayDigits(read.length)} من ${displayDigits(r.storiesTotal)}',
    child: Column(
      key: const Key('report_stories'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (last == null)
          Text('لم تكتمل قصة بعد. قصة مع الراوي قبل النوم بداية لطيفة.',
              style: t.bodyMedium?.copyWith(height: 1.6))
        else ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in read.reversed.take(shown))
                chip(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_rounded,
                        size: 16, color: Color(0xFF3E7D2C)),
                    const SizedBox(width: 4),
                    Flexible(child: Text(s.title, style: t.labelMedium)),
                  ],
                )),
              if (read.length > shown)
                chip(Text(
                    'و${counted(read.length - shown, 'قصة', 'قصتان', 'قصص', 'قصة')} غيرها',
                    style: t.labelMedium)),
            ],
          ),
          if (last.lesson case final lesson?) ...[
            const SizedBox(height: 12),
            Text('تحدّثا عن «${last.title}»، واسأل طفلك: ماذا تعلّمت منها؟',
                style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('العبرة: $lesson',
                key: const Key('report_story_lesson'),
                style: t.bodyMedium?.copyWith(height: 1.6)),
          ],
        ],
      ],
    ),
  );
}

/// ألعاب العربية: أين وصل في كل لعبة، ونصيحة واحدة لما يجرّبه بعدها.
Widget _gamesCard(TextTheme t, ChildReport r) {
  final tip = gamesTip(r.child.band(), r.games);
  return _Card(
    emoji: '🎈',
    title: 'العربية باللعب',
    child: Column(
      key: const Key('report_games'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final g in r.games) _GameRow(game: g),
        if (tip != null) ...[
          const SizedBox(height: 8),
          Text(tip,
              key: const Key('report_games_tip'),
              style: t.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w700, height: 1.6)),
        ],
      ],
    ),
  );
}

class _GameRow extends StatelessWidget {
  const _GameRow({required this.game});

  final GameStat game;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final g = game;
    return Padding(
      key: Key('report_game_${g.id}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Center(child: EmojiOrText(g.emoji, size: 24)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.title, style: t.titleSmall),
                const SizedBox(height: 4),
                if (!g.played)
                  Text('لم تُجرَّب بعد',
                      style: t.bodySmall?.copyWith(
                          color: AppColors.navy.withValues(alpha: 0.72)))
                else if (g.levels.isNotEmpty)
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      for (final (i, s) in g.levels.indexed)
                        _LevelStars(level: i, stars: s),
                    ],
                  )
                else
                  Text(g.progress ?? '', style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// نجوم مستوى واحد: رمزه (نبتة، فرع، شجرة كما في الألعاب) وثلاث نجوم.
class _LevelStars extends StatelessWidget {
  const _LevelStars({required this.level, required this.stars});

  final int level;
  final int stars;

  static const _icons = ['🌱', '🌿', '🌳'];
  static const _names = ['سهل', 'متوسط', 'صعب'];

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: stars == 0
            ? '${_names[level]}: لم يُلعب بعد'
            : '${_names[level]}: ${displayDigits(stars)} من ${displayDigits(3)} نجوم',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
                opacity: stars == 0 ? 0.45 : 1,
                child: EmojiOrText(_icons[level], size: 14)),
            const SizedBox(width: 2),
            for (var k = 1; k <= 3; k++) StarMark(won: k <= stars, size: 15),
          ],
        ),
      );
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الحالة في آخر السطر، أو تحت الاسم إن لم يسعهما.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(skill.title, style: t.titleSmall),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  if (weakest)
                    Container(
                      key: const Key('skill_focus'),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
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
            ],
          ),
          const SizedBox(height: 6),
          GlossyBar(
            value: skill.ratio,
            height: 12,
            color: skill.finished ? AppColors.leaf : AppColors.deepGold,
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

List<(String, DateTime?)> _unitsDone(
    List<CourseSession> all, Map<String, DateTime?> done) {
  final units = <int, List<CourseSession>>{};
  for (final s in all) {
    units.putIfAbsent(s.unit, () => []).add(s);
  }
  return [
    for (final sessions in units.values)
      if (sessions.every((s) => s.isDone(done.keys.toSet())))
        (sessions.last.unitTitle, _finishedOn(sessions, done))
  ];
}

/// آخر يوم أُتمّ فيه درس من [sessions].
DateTime? _finishedOn(
    Iterable<CourseSession> sessions, Map<String, DateTime?> done) {
  final days = [
    for (final s in sessions)
      for (final l in s.lessons)
        if (done[l] case final on?) on
  ];
  return days.isEmpty ? null : days.reduce((a, b) => a.isAfter(b) ? a : b);
}
