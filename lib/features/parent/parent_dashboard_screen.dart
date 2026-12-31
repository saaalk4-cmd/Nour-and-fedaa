import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app.dart';
import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/lantern_note.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/save_notice.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../data/recitation/voice.dart';
import '../../domain/reminders.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/course_level.dart';
import '../../domain/course_session.dart';
import '../../domain/level_check.dart';
import '../home/sections.dart';
import 'hand_over.dart';
import 'parent_card.dart';

/// مستوى انتقل عنه الطفل لأنه كبر، قبل أن يكمل حصصه.
typedef _Unfinished = ({CourseLevel level, int completed, int total});

class _ChildStats {
  const _ChildStats(this.lessons, this.totalMinutes, this.todayMinutes,
      this.placement, this.badges, this.dueReviews, this.unfinished);
  final int lessons;
  final int totalMinutes;
  final int todayMinutes;
  final Placement placement;
  final List<String> badges;
  final int dueReviews;
  final _Unfinished? unfinished;
}

Future<_Unfinished?> _unfinished(Ref ref, Child child) async {
  final level = child.outgrown();
  if (level == null) return null;
  final (:completed, :total, current: _) = courseProgress(
      await ref.watch(sessionRepositoryProvider).forLevel(level), {
    for (final (id, _)
        in await ref.watch(progressRepositoryProvider).completed(child.id))
      id
  });
  return completed == 0 || completed == total
      ? null
      : (level: level, completed: completed, total: total);
}

final _childStatsProvider =
    screenDataFor<_ChildStats, int>((ref, childId) async {
  ref.eachNews();
  final repo = ref.watch(childRepositoryProvider);
  final lessons = await repo.completedLessons(childId);
  final seconds = await repo.totalSecondsUsed(childId);
  final today = await ref
      .watch(usageRepositoryProvider)
      .secondsOn(childId, DateTime.now());
  final placement = await ref.watch(placementRepositoryProvider).of(childId);
  final badges = await ref.watch(badgeRepositoryProvider).earned(childId);
  final child = await repo.byId(childId);
  final due = child == null ? 0 : (await reviewsToday(ref, child)).length;
  return _ChildStats(lessons, seconds ~/ 60, today ~/ 60, placement, badges,
      due, child == null ? null : await _unfinished(ref, child));
});

/// ذاكرة الهاتف ممتلئة: خبر ثابت ما دامت كذلك، ويُسأل عنها كلما عاد ولي الأمر.
class _RoomNote extends ConsumerStatefulWidget {
  const _RoomNote();

  @override
  ConsumerState<_RoomNote> createState() => _RoomNoteState();
}

class _RoomNoteState extends ConsumerState<_RoomNote> {
  late final AppLifecycleListener _phone;

  @override
  void initState() {
    super.initState();
    _phone =
        AppLifecycleListener(onResume: () => ref.invalidate(hasRoomProvider));
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ref.watch(hasRoomProvider).valueOrNull ?? true
          ? const SizedBox.shrink()
          : const Padding(
              key: Key('no_room'),
              padding: EdgeInsets.only(bottom: 12),
              child: ParentCard(
                child: NoteRow(
                  SaveNotice.title,
                  line: 'ذاكرة الهاتف ممتلئة على الأغلب، فلا يُحفظ ما يتعلّمه '
                      'أطفالك ولا ما تغيّره هنا. أفرغ قليلًا منها ثم ارجع إلى '
                      'التطبيق.',
                  sign: SaveNotice.sign,
                ),
              ),
            );
}

const _trackNames = {
  'quran': 'قرآني',
  'salah': 'صلاتي',
  'maa_la_yasa': 'ما لا يسع الطفل جهله',
  'arabic': 'عربيتي',
};

String limitLabel(int m) => m == 0 ? 'بلا حد' : '${displayDigits(m)} دقيقة';

class ParentDashboardScreen extends ConsumerStatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  ConsumerState<ParentDashboardScreen> createState() =>
      _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends ConsumerState<ParentDashboardScreen> {
  // وقت ولي الأمر في لوحته لا يُحسب من وقت الطفل.
  late final UsagePause _childTime;

  @override
  void initState() {
    super.initState();
    _childTime = ref.read(usagePauseProvider)..hold();
  }

  @override
  void dispose() {
    _childTime.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider);
    final states =
        ref.watch(sectionStatesProvider).valueOrNull ?? const <String, bool>{};
    final limit = ref.watch(dailyLimitProvider).valueOrNull ??
        SettingsRepository.defaultDailyLimitMinutes;

    const ground = Color(0xFFF4EEE2);
    final bar = AppBar(title: const Text('لوحة ولي الأمر'));
    if (children.hasError) {
      return Scaffold(
          backgroundColor: ground,
          appBar: bar,
          body: const NotRead(forParents: true));
    }
    return Scaffold(
      backgroundColor: ground,
      appBar: bar,
      body: WhenReady(
          data: [
            childrenProvider,
            hasRoomProvider,
            sectionStatesProvider,
            dailyLimitProvider,
            reminderSettingsProvider,
            aloneOnScreenProvider,
            for (final c in children.valueOrNull ?? const <Child>[]) ...[
              _childStatsProvider(c.id),
              questionBoxProvider(c.id),
            ],
          ],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32)
                .clearOfSystemBar(context),
            children: [
              const _RoomNote(),
              const HandOver(),
              ParentCard(
                  child: ListTile(
                key: const Key('parents_corner_tile'),
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('قسم الوالدين'),
                subtitle: const Text(
                    'الرمز السري، التلاوة بلا إنترنت، المنهج ومصادره، الخصوصية'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/parent/about'),
              )),
              const ParentHeading('👨‍👩‍👧', 'الأطفال'),
              Column(
                children: [
                  for (final c in children.valueOrNull ?? const <Child>[])
                    _ChildCard(child: c)
                ],
              ),
              OutlinedButton.icon(
                key: const Key('add_child'),
                onPressed: () => context.push('/onboarding/child'),
                icon: const Icon(Icons.add),
                label: const Text('إضافة طفل'),
              ),
              const ParentHeading('⏱️', 'الحد اليومي للاستخدام'),
              ParentCard(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'الموصى به للصغار نصف ساعة أو أقل، والأفضل المشاركة مع الطفل. '
                      'و«ركن الاستماع» لا يُحسب منه، فهو يُسمع والشاشة مطفأة.'),
                  const SizedBox(height: 8),
                  ChipWrap(
                    children: [
                      for (final m in SettingsRepository.dailyLimitChoices)
                        ChoiceChip(
                          key: Key('limit_$m'),
                          label: Text(limitLabel(m)),
                          selected: limit == m,
                          onSelected: (_) async {
                            final app = ref.app;
                            await app
                                .read(settingsRepositoryProvider)
                                .setDailyLimitMinutes(m);
                            app.invalidate(dailyLimitProvider);
                            app
                                .read(syncServiceProvider)
                                ?.pushSettingsInBackground();
                          },
                        ),
                    ],
                  ),
                ],
              )),
              const ParentHeading('🔔', 'التذكيرات والأصوات'),
              const ParentCard(
                  child: Column(children: [
                _RemindersSection(),
                _SfxSwitch(),
                ComfortSwitches(),
              ])),
              const ParentHeading('🧩', 'الأقسام الظاهرة للأطفال'),
              ParentCard(
                  child: Column(children: [
                for (final s in appSections)
                  SwitchListTile(
                    title: EmojiText('${s.emoji}  ${s.title}'),
                    subtitle: ref.watch(pausedSectionsProvider).contains(s.id)
                        ? const Text('موقوف مؤقتًا من فريق براق للمراجعة')
                        : null,
                    value: states[s.id] ?? true,
                    onChanged: (v) async {
                      final app = ref.app;
                      await app
                          .read(settingsRepositoryProvider)
                          .setSectionEnabled(s.id, v);
                      app.invalidate(sectionStatesProvider);
                      app.read(syncServiceProvider)?.pushSettingsInBackground();
                    },
                  ),
              ])),
            ],
          )),
    );
  }
}

class _ChildCard extends ConsumerWidget {
  const _ChildCard({required this.child});

  final Child child;

  /// ويبدأ من أول مستوى في الفئة، إلا إن حُدّد [level]، أو كان في الفئة نفسها من قبل.
  Future<void> _changeBand(WidgetRef ref, AgeBand? b,
      {CourseLevel? level}) async {
    final app = ref.app;
    final now = child.course();
    if (now.band == (b ?? bandForAge(child.ageYears()))) level ??= now;
    await app.read(childRepositoryProvider).setBand(child.id, b, level: level);
    app
        .read(syncServiceProvider)
        ?.pushChildInBackground(child.id, chosen: true);
    app.invalidate(childrenProvider);
    app.invalidate(selectedChildProvider);
    app.invalidate(_childStatsProvider(child.id));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final app = ref.app;
    // هاتف آخر للأسرة لا يُحذف منه الطفل، ويعيده إلى الحساب إن فُتح.
    final inAccount = app.read(syncServiceProvider) != null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text('حذف ${child.nickname}؟'),
        content: Text(inAccount
            ? 'سيُحذف ملف الطفل وتقدّمه من هذا الهاتف ومن حساب الأسرة نهائيًا، '
                'ومعهما تسجيلات «سمّعني» على هذا الهاتف.\n\n'
                'وإن كان الطفل على هاتف آخر للأسرة فاحذفه منه أيضًا.'
            : 'سيُحذف ملف الطفل وتقدّمه وتسجيلات «سمّعني» من هذا الهاتف نهائيًا.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع')),
          TextButton(
              key: const Key('confirm_delete'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    await app.read(childRepositoryProvider).delete(child.id);
    // تسجيلات «سمّعني» للطفل على الجهاز تُحذف معه.
    try {
      await app.read(recitationStoreProvider).deleteChild(child.id);
    } catch (_) {/* لا نوقف حذف الطفل بسبب ملفات محلية */}
    final cloudId = child.cloudId;
    if (cloudId != null) {
      app.read(syncServiceProvider)?.deleteChildInBackground(cloudId);
    }
    if (app.read(selectedChildIdProvider) == child.id) {
      app.read(selectedChildIdProvider.notifier).state = null;
    }
    app.invalidate(childrenProvider);
    app.invalidate(selectedChildProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(_childStatsProvider(child.id));
    final auto = bandForAge(child.ageYears());
    final questions = ref.watch(questionBoxProvider(child.id)).valueOrNull;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border(top: BorderSide(color: AppColors.gold, width: 5)),
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: EmojiText('${child.avatarEmoji} ${child.nickname}',
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                IconButton(
                  key: Key('report_${child.id}'),
                  tooltip: 'تقرير الأسبوع',
                  onPressed: () => context.push('/parent/report/${child.id}'),
                  icon: const Icon(Icons.insights_outlined),
                ),
                IconButton(
                  key: Key('delete_${child.id}'),
                  tooltip: 'حذف',
                  onPressed: () => _delete(context, ref),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            EmojiText('العمر ${yearCount(child.ageYears())}   •   '
                'المستوى: ${child.course().label}   •   '
                '⭐ ${displayDigits(child.stars)}'),
            const SizedBox(height: 8),
            stats.when(
              loading: () => const Text('...'),
              error: (_, __) => const Text('—'),
              data: (s) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('دروس مكتملة: ${displayDigits(s.lessons)}   •   '
                      'اليوم: ${displayDigits(s.todayMinutes)}\u00A0د   •   '
                      'الإجمالي: ${displayDigits(s.totalMinutes)}\u00A0د'),
                  if (s.dueReviews > 0) ...[
                    const SizedBox(height: 6),
                    Text('باقٍ من مراجعة اليوم: ${lessonCount(s.dueReviews)}'),
                  ],
                  if (s.badges.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    EmojiText('الشارات: ${[
                      for (final id in s.badges)
                        if (badgeById(id) != null)
                          '${badgeById(id)!.emoji} ${badgeById(id)!.title}'
                    ].join('  ')}'),
                  ],
                  if (s.placement.fits(child.band()) &&
                      s.placement.levels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'مستوى البداية: ${[
                        for (final e in s.placement.levels.entries)
                          '${_trackNames[e.key] ?? e.key} ${displayDigits(e.value)}'
                      ].join(' • ')}',
                    ),
                  ],
                  if (s.unfinished case final before?)
                    _OutgrownNote(
                      child: child,
                      before: before,
                      onFinishFirst: () => _changeBand(ref, before.level.band,
                          level: before.level),
                    ),
                ],
              ),
            ),
            if (questions != null &&
                (child.band() == AgeBand.murahiqun || questions.all.isNotEmpty))
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  key: Key('questions_${child.id}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(questions.waiting == 0
                      ? Icons.chat_bubble_outline
                      : Icons.mark_chat_unread_outlined),
                  title: Text('أسئلة ${child.nickname}'),
                  subtitle: Text(questions.forParent),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/parent/questions/${child.id}'),
                ),
              ),
            const SizedBox(height: 10),
            const Text('الفئة'),
            ChipWrap(
              children: [
                ChoiceChip(
                  key: Key('band_auto_${child.id}'),
                  label: Text('تلقائي (${auto.label})'),
                  selected: child.bandOverride == null,
                  onSelected: (on) => on ? _changeBand(ref, null) : null,
                ),
                for (final b in AgeBand.values)
                  ChoiceChip(
                    key: Key('band_${b.name}_${child.id}'),
                    label: Text(b.label),
                    selected: child.bandOverride == b,
                    onSelected: (on) => on ? _changeBand(ref, b) : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// لماذا تغيّرت رئيسية الطفل حين كبر، وزر يعيده إلى مستواه حتى يكمله.
class _OutgrownNote extends StatelessWidget {
  _OutgrownNote(
      {required this.child, required this.before, required this.onFinishFirst})
      : super(key: Key('outgrown_${child.id}'));

  final Child child;
  final _Unfinished before;
  final VoidCallback onFinishFirst;

  @override
  Widget build(BuildContext context) {
    final (:level, :completed, :total) = before;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4DE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmojiText('🎓 أتمّ طفلك ${yearCount(child.ageYears())}، فانتقل إلى '
              '«${child.course().label}». وكان قد أتمّ '
              '${displayDigits(completed)} من ${sessionCount(total)} في '
              '«${level.label}»، ويمكنه أن يكمله أولًا ثم ينتقل.'),
          const SizedBox(height: 10),
          OutlinedButton(
            key: Key('finish_outgrown_${child.id}'),
            onPressed: onFinishFirst,
            child: Text('إكمال «${level.label}» أولًا'),
          ),
        ],
      ),
    );
  }
}

/// تذكيرات ولي الأمر: مطفأة حتى يفعّلها هو، وتذهب إليه لا إلى الطفل.
class _RemindersSection extends ConsumerWidget {
  const _RemindersSection();

  static String hourLabel(int h) => h < 12
      ? '${displayDigits(h)} صباحًا'
      : '${displayDigits(h == 12 ? 12 : h - 12)} مساءً';

  Future<void> _save(
      BuildContext context, WidgetRef ref, ReminderSettings next) async {
    final app = ref.app;
    final turningOn = (next.daily || next.weekly);
    if (turningOn) {
      final ok = await app.read(reminderSchedulerProvider).requestPermission();
      if (!ok) {
        if (context.mounted) {
          say(ScaffoldMessenger.of(context),
              'اسمح لبراق بالإشعارات من إعدادات الهاتف لتصلك التذكيرات',
              sign: Icons.notifications_off_rounded);
        }
        return;
      }
    }
    await app.read(settingsRepositoryProvider).setReminderSettings(next);
    app.invalidate(reminderSettingsProvider);
    await app.read(reminderServiceProvider).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(reminderSettingsProvider).valueOrNull ??
        const ReminderSettings();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('التذكير', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text('يصلك أنت لا طفلك، ولا يصل في يوم أتمّ فيه طفلك درسه. '
            'وقد يؤخّره الهاتف إلى نحو ساعة ليوفّر بطاريته.'),
        SwitchListTile(
          key: const Key('reminder_daily'),
          title: const Text('تذكير يومي بحصة اليوم'),
          value: s.daily,
          onChanged: (v) => _save(context, ref, s.copyWith(daily: v)),
        ),
        if (s.daily)
          ChipWrap(
            children: [
              for (final h in ReminderSettings.hourChoices)
                ChoiceChip(
                  key: Key('reminder_hour_$h'),
                  label: Text(hourLabel(h)),
                  selected: s.hour == h,
                  onSelected: (_) => _save(context, ref, s.copyWith(hour: h)),
                ),
            ],
          ),
        SwitchListTile(
          key: const Key('reminder_weekly'),
          title: const Text('ملخص الأسبوع يوم الجمعة'),
          value: s.weekly,
          onChanged: (v) => _save(context, ref, s.copyWith(weekly: v)),
        ),
      ],
    );
  }
}

/// أصوات التفاعل والاهتزاز داخل الدروس (مفعّلة افتراضيًا).
class _SfxSwitch extends ConsumerStatefulWidget {
  const _SfxSwitch();

  @override
  ConsumerState<_SfxSwitch> createState() => _SfxSwitchState();
}

/// الوضع الهادئ والخط الكبير: سهولة الوصول.
class ComfortSwitches extends ConsumerWidget {
  const ComfortSwitches({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        children: [
          SwitchListTile(
            key: const Key('calm_switch'),
            title: const EmojiText('🌿  الوضع الهادئ'),
            subtitle:
                const Text('بلا حركة ولا أصوات تفاعل، لمن يتضايق من المؤثرات'),
            value: ref.watch(calmModeProvider),
            onChanged: (v) async {
              ref.read(calmModeProvider.notifier).state = v;
              final settings = ref.read(settingsRepositoryProvider);
              Sfx.enabled = !v && await settings.sfxEnabled();
              await settings.setCalmMode(v);
            },
          ),
          SwitchListTile(
            key: const Key('big_text_switch'),
            title: const EmojiText('🔎  خط أكبر'),
            subtitle: const Text('يكبّر الكلام في كل التطبيق'),
            value: ref.watch(bigTextProvider),
            onChanged: (v) async {
              ref.read(bigTextProvider.notifier).state = v;
              await ref.read(settingsRepositoryProvider).setBigText(v);
            },
          ),
        ],
      );
}

class _SfxSwitchState extends ConsumerState<_SfxSwitch> {
  bool _on = Sfx.enabled;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        key: const Key('sfx_switch'),
        title: const EmojiText('🔔  أصوات التفاعل والاهتزاز'),
        subtitle: const Text('نقرة خفيفة، وجرس عند الإجابة الصحيحة'),
        value: _on,
        onChanged: (v) async {
          setState(() => _on = v);
          Sfx.enabled = v && !ref.read(calmModeProvider);
          await ref.read(settingsRepositoryProvider).setSfxEnabled(v);
        },
      );
}
