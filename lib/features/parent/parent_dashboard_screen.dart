import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app.dart';
import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../data/recitation/voice.dart';
import '../../domain/reminders.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../home/sections.dart';

class _ChildStats {
  const _ChildStats(this.lessons, this.totalMinutes, this.todayMinutes,
      this.levels, this.badges, this.dueReviews);
  final int lessons;
  final int totalMinutes;
  final int todayMinutes;
  final Map<String, int> levels;
  final List<String> badges;
  final int dueReviews;
}

final _childStatsProvider =
    FutureProvider.autoDispose.family<_ChildStats, int>((ref, childId) async {
  final repo = ref.watch(childRepositoryProvider);
  final lessons = await repo.completedLessons(childId);
  final seconds = await repo.totalSecondsUsed(childId);
  final today = await ref
      .watch(usageRepositoryProvider)
      .secondsOn(childId, DateTime.now());
  final levels = await ref.watch(placementRepositoryProvider).levels(childId);
  final badges = await ref.watch(badgeRepositoryProvider).earned(childId);
  final due = (await ref.watch(reviewRepositoryProvider).due(childId)).length;
  return _ChildStats(lessons, seconds ~/ 60, today ~/ 60, levels, badges, due);
});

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
  late final StateController<bool> _paused;

  @override
  void initState() {
    super.initState();
    // وقت ولي الأمر في لوحته لا يُحسب من وقت الطفل.
    _paused = ref.read(usagePausedProvider.notifier);
    Future.microtask(() => _paused.state = true);
  }

  @override
  void dispose() {
    _paused.state = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider);
    final states =
        ref.watch(sectionStatesProvider).valueOrNull ?? const <String, bool>{};
    final limit = ref.watch(dailyLimitProvider).valueOrNull ??
        SettingsRepository.defaultDailyLimitMinutes;
    final titleStyle = Theme.of(context).textTheme.titleLarge;

    return Scaffold(
      backgroundColor: const Color(0xFFF4EEE2),
      appBar: AppBar(title: const Text('لوحة ولي الأمر')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _Section(
              child: ListTile(
            key: const Key('parents_corner_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('قسم الوالدين'),
            subtitle:
                const Text('المنهج، المصادر وحالة المراجعة، الخصوصية، الرمز'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/parent/about'),
          )),
          _Heading('👨‍👩‍👧', 'الأطفال', titleStyle),
          children.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('تعذر تحميل البيانات'),
            data: (list) => Column(
              children: [for (final c in list) _ChildCard(child: c)],
            ),
          ),
          OutlinedButton.icon(
            key: const Key('add_child'),
            onPressed: () => context.push('/onboarding/child'),
            icon: const Icon(Icons.add),
            label: const Text('إضافة طفل'),
          ),
          _Heading('⏱️', 'الحد اليومي للاستخدام', titleStyle),
          _Section(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'الموصى به للصغار نصف ساعة أو أقل، والأفضل المشاركة مع الطفل'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in SettingsRepository.dailyLimitChoices)
                    ChoiceChip(
                      key: Key('limit_$m'),
                      label: Text(limitLabel(m)),
                      selected: limit == m,
                      onSelected: (_) async {
                        await ref
                            .read(settingsRepositoryProvider)
                            .setDailyLimitMinutes(m);
                        ref.invalidate(dailyLimitProvider);
                        ref
                            .read(syncServiceProvider)
                            ?.pushSettingsInBackground();
                      },
                    ),
                ],
              ),
            ],
          )),
          _Heading('🔔', 'التذكيرات والأصوات', titleStyle),
          const _Section(
              child: Column(children: [
            _RemindersSection(),
            _SfxSwitch(),
            ComfortSwitches(),
          ])),
          _Heading('🧩', 'الأقسام الظاهرة للأطفال', titleStyle),
          _Section(
              child: Column(children: [
            for (final s in appSections)
              SwitchListTile(
                title: Text('${s.emoji}  ${s.title}'),
                subtitle: ref.watch(pausedSectionsProvider).contains(s.id)
                    ? const Text('موقوف مؤقتًا من فريق براق للمراجعة')
                    : null,
                value: states[s.id] ?? true,
                onChanged: (v) async {
                  await ref
                      .read(settingsRepositoryProvider)
                      .setSectionEnabled(s.id, v);
                  ref.invalidate(sectionStatesProvider);
                  ref.read(syncServiceProvider)?.pushSettingsInBackground();
                },
              ),
          ])),
        ],
      ),
    );
  }
}

/// عنوان قسم في اللوحة.
class _Heading extends StatelessWidget {
  const _Heading(this.icon, this.text, this.style);
  final String icon, text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Text('$icon  $text', style: style),
      );
}

/// بطاقة بيضاء تجمع إعدادات متقاربة.
class _Section extends StatelessWidget {
  const _Section({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        // Material لا Container ملوّن: حتى تظهر لمسات القوائم بداخله.
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      );
}

class _ChildCard extends ConsumerWidget {
  const _ChildCard({required this.child});

  final Child child;

  Future<void> _changeBand(
      BuildContext context, WidgetRef ref, AgeBand? b) async {
    await ref.read(childRepositoryProvider).setBand(child.id, b);
    ref.read(syncServiceProvider)?.pushChildInBackground(child.id);
    ref.invalidate(childrenProvider);
    ref.invalidate(selectedChildProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف ${child.nickname}؟'),
        content: const Text(
            'سيُحذف ملف الطفل وتقدّمه وتسجيلات «سمّعني» من هذا الهاتف نهائيًا.'),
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
    await ref.read(childRepositoryProvider).delete(child.id);
    // تسجيلات «سمّعني» للطفل على الجهاز تُحذف معه.
    try {
      await ref.read(recitationStoreProvider).deleteChild(child.id);
    } catch (_) {/* لا نوقف حذف الطفل بسبب ملفات محلية */}
    final cloudId = child.cloudId;
    if (cloudId != null) {
      ref.read(syncServiceProvider)?.deleteChildInBackground(cloudId);
    }
    if (ref.read(selectedChildIdProvider) == child.id) {
      ref.read(selectedChildIdProvider.notifier).state = null;
    }
    ref.invalidate(childrenProvider);
    ref.invalidate(selectedChildProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(_childStatsProvider(child.id));
    final auto = bandForAge(child.ageYears());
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
                  child: Text('${child.avatarEmoji} ${child.nickname}',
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
            Text('العمر ${displayDigits(child.ageYears())} سنة   •   '
                'المستوى ${displayDigits(child.level)}   •   '
                '⭐ ${displayDigits(child.stars)}'),
            const SizedBox(height: 8),
            stats.when(
              loading: () => const Text('...'),
              error: (_, __) => const Text('—'),
              data: (s) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('دروس مكتملة: ${displayDigits(s.lessons)}   •   '
                      'اليوم: ${displayDigits(s.todayMinutes)} د   •   '
                      'الإجمالي: ${displayDigits(s.totalMinutes)} د'),
                  if (s.dueReviews > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                        'مراجعات مستحقة اليوم: ${displayDigits(s.dueReviews)}'),
                  ],
                  if (s.badges.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('الشارات: ${[
                      for (final id in s.badges)
                        if (badgeById(id) != null)
                          '${badgeById(id)!.emoji} ${badgeById(id)!.title}'
                    ].join('  ')}'),
                  ],
                  if (s.levels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'مستوى البداية: ${[
                        for (final e in s.levels.entries)
                          '${_trackNames[e.key] ?? e.key} ${displayDigits(e.value)}'
                      ].join(' • ')}',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text('الفئة'),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: Key('band_auto_${child.id}'),
                  label: Text('تلقائي (${auto.label})'),
                  selected: child.bandOverride == null,
                  onSelected: (_) => _changeBand(context, ref, null),
                ),
                for (final b in AgeBand.values)
                  ChoiceChip(
                    key: Key('band_${b.name}_${child.id}'),
                    label: Text(b.label),
                    selected: child.bandOverride == b,
                    onSelected: (_) => _changeBand(context, ref, b),
                  ),
              ],
            ),
          ],
        ),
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
    final turningOn = (next.daily || next.weekly);
    if (turningOn) {
      final ok = await ref.read(reminderSchedulerProvider).requestPermission();
      if (!ok) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'اسمح لبراق بالإشعارات من إعدادات الهاتف لتصلك التذكيرات')));
        }
        return;
      }
    }
    await ref.read(settingsRepositoryProvider).setReminderSettings(next);
    ref.invalidate(reminderSettingsProvider);
    await ref.read(reminderServiceProvider).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(reminderSettingsProvider).valueOrNull ??
        const ReminderSettings();
    final titleStyle = Theme.of(context).textTheme.titleLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('التذكير', style: titleStyle),
        const SizedBox(height: 4),
        const Text('يصلك أنت لا طفلك، ولا يصل في يوم أتمّ فيه طفلك درسه'),
        SwitchListTile(
          key: const Key('reminder_daily'),
          contentPadding: EdgeInsets.zero,
          title: const Text('تذكير يومي بحصة اليوم'),
          value: s.daily,
          onChanged: (v) => _save(context, ref, s.copyWith(daily: v)),
        ),
        if (s.daily)
          Wrap(
            spacing: 8,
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
          contentPadding: EdgeInsets.zero,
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
            title: const Text('🌿  الوضع الهادئ'),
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
            title: const Text('🔠  خط أكبر'),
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
        title: const Text('🔔  أصوات التفاعل والاهتزاز'),
        subtitle: const Text('نقرة خفيفة، وجرس عند الإجابة الصحيحة'),
        value: _on,
        onChanged: (v) async {
          setState(() => _on = v);
          Sfx.enabled = v && !ref.read(calmModeProvider);
          await ref.read(settingsRepositoryProvider).setSfxEnabled(v);
        },
      );
}
