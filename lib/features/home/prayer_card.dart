import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/prayer_log.dart';

/// اليوم الحالي (يُثبَّت في الاختبارات).
class PrayerClock {
  static DateTime Function() now = DateTime.now;
}

/// سجل صلوات طفل معيّن (للرئيسية وتقرير ولي الأمر).
final prayerLogProvider =
    FutureProvider.family<PrayerLog, int>((ref, childId) async {
  final raw =
      await ref.read(settingsRepositoryProvider).read(PrayerLog.key(childId));
  return PrayerLog.decode(raw, now: PrayerClock.now());
});

/// طابور حفظ لكل حاوية مزوّدات: الضغطات تُنفَّذ بالترتيب فلا تمحو ضغطةٌ
/// سريعة أختها.
final _queues = Expando<Future<void>>('prayer_queue');

/// يعلّم الصلاة أو يلغي علامتها ويحفظ السجل، ولا يتوقف الحفظ إن أُغلقت
/// الشاشة في أثنائه.
Future<void> togglePrayer(
    BuildContext context, int childId, DateTime day, Prayer p) {
  final container = ProviderScope.containerOf(context, listen: false);
  final settings = container.read(settingsRepositoryProvider);
  final run = (_queues[container] ?? Future<void>.value()).then((_) async {
    final key = PrayerLog.key(childId);
    final log =
        PrayerLog.decode(await settings.read(key), now: PrayerClock.now());
    await settings.write(key, log.toggle(day, p).encode());
    container.invalidate(prayerLogProvider(childId));
  });
  _queues[container] = run.catchError((_) {});
  return run;
}

const _weekdays = [
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد'
];

/// بطاقة «صلواتي اليوم» في الرئيسية (من 7 سنوات). بلا نجوم ولا مكافآت.
class PrayerTodayCard extends ConsumerStatefulWidget {
  const PrayerTodayCard(
      {super.key, this.padding = const EdgeInsets.only(bottom: 14)});

  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<PrayerTodayCard> createState() => _PrayerTodayCardState();
}

class _PrayerTodayCardState extends ConsumerState<PrayerTodayCard> {
  /// يزيد حين يكمل الطفل الخمس بيده الآن، فتنطلق الاحتفالية مرة واحدة
  /// (لا كلما فُتحت الرئيسية).
  var _celebrations = 0;

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    if (child == null || child.ageYears() < prayerTrackerMinAge) {
      return const SizedBox.shrink();
    }
    final log =
        ref.watch(prayerLogProvider(child.id)).valueOrNull ?? const PrayerLog();
    final today = PrayerClock.now();
    final count = log.countOn(today);
    final total = Prayer.values.length;
    final all = count == total;
    return Padding(
      padding: widget.padding,
      child: ConfettiBurst(
        key: ValueKey('prayer_confetti_$_celebrations'),
        play: _celebrations > 0,
        count: 40,
        child: AnimatedContainer(
          key: const Key('prayer_today_card'),
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: all ? const Color(0xFFEFF9E9) : Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
                color: all ? AppColors.leaf : const Color(0xFFEFE4CC),
                width: 2),
            boxShadow: [
              BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.1),
                  blurRadius: 12,
                  offset: const Offset(0, 5)),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 4),
                  const EmojiOrText('🕌', size: 26),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: WholeWords('صلواتي اليوم',
                        style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                      color: all
                          ? AppColors.leaf.withValues(alpha: 0.18)
                          : const Color(0xFFF6EFDF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                        '${displayDigits(count)}/${displayDigits(total)}',
                        key: const Key('prayer_today_count'),
                        style: TextStyle(
                            color:
                                all ? const Color(0xFF2E7D32) : AppColors.navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                  ),
                  Semantics(
                    label: 'صلواتي هذا الأسبوع',
                    button: true,
                    excludeSemantics: true,
                    onTap: () => context.push('/prayers'),
                    child: IconButton(
                      key: const Key('open_prayer_week'),
                      onPressed: () => context.push('/prayers'),
                      icon: const Icon(Icons.calendar_month_rounded,
                          color: AppColors.navy),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LayoutBuilder(builder: (context, box) {
                final names = Prayer.values.map((p) => p.label);
                double inside(int inRow) => box.maxWidth / inRow - 6;
                // صف واحد، أو صفّان إن كبرت الأسماء عنه.
                final inRow = roomFor(context, names, _PrayerDot.nameStyle,
                            inside(total)) >=
                        nearFull
                    ? total
                    : 3;
                final nameSize = sizeToFit(
                    context, names, _PrayerDot.nameStyle, inside(inRow));
                return Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final p in Prayer.values)
                      SizedBox(
                        width: box.maxWidth / inRow,
                        child: _PrayerDot(
                          prayer: p,
                          nameSize: nameSize,
                          done: log.done(today, p),
                          onTap: () {
                            final was = log.done(today, p);
                            final completes = !was && count == total - 1;
                            Sfx.play(completes
                                ? SfxSound.cheer
                                : was
                                    ? SfxSound.tap
                                    : SfxSound.correct);
                            if (completes) setState(() => _celebrations++);
                            togglePrayer(context, child.id, today, p);
                          },
                        ),
                      ),
                  ],
                );
              }),
              if (all) ...[
                const SizedBox(height: 8),
                const PopIn(
                  child: EmojiText('صلّيت الخمس اليوم 🌟',
                      key: Key('prayer_all_done'),
                      style: TextStyle(
                          color: Color(0xFF2E7D32),
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrayerDot extends StatelessWidget {
  const _PrayerDot(
      {required this.prayer,
      required this.nameSize,
      required this.done,
      required this.onTap});

  static const nameStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w800);

  final Prayer prayer;

  /// حجم واحد لأسماء الصلوات الخمس.
  final double nameSize;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: 'صلاة ${prayer.label}',
        checked: done,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          key: Key('prayer_${prayer.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: done ? 1.06 : 1,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: done
                          ? const RadialGradient(
                              colors: [Color(0xFFFFE9A8), AppColors.gold])
                          : null,
                      color: done ? null : const Color(0xFFF3EEE3),
                      border: Border.all(
                          color: done ? Colors.white : const Color(0xFFE3D8C2),
                          width: 3),
                      boxShadow: done
                          ? [
                              BoxShadow(
                                  color: AppColors.gold.withValues(alpha: 0.45),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3)),
                            ]
                          : null,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: done ? 1 : 0.5,
                          child: EmojiOrText(prayer.emoji, size: 25),
                        ),
                        if (done)
                          const Positioned(
                            bottom: -7,
                            right: -7,
                            child: PopIn(
                              child: CircleAvatar(
                                radius: 11,
                                backgroundColor: AppColors.leaf,
                                child: Icon(Icons.check_rounded,
                                    size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(prayer.label,
                    style: nameStyle.copyWith(
                        fontSize: nameSize,
                        color:
                            AppColors.navy.withValues(alpha: done ? 1 : 0.7))),
              ],
            ),
          ),
        ),
      );
}

/// «صلواتي هذا الأسبوع»: سبعة أيام، والطفل يصحّح اليوم وأمس فقط.
/// لا سلاسل ولا لوم على يوم ناقص.
class PrayerWeekScreen extends ConsumerWidget {
  const PrayerWeekScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final log = child == null
        ? const PrayerLog()
        : ref.watch(prayerLogProvider(child.id)).valueOrNull ??
            const PrayerLog();
    final today = PrayerClock.now();
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: const Text('صلواتي هذا الأسبوع'),
      ),
      body: WhenReady(
          data: [if (child != null) prayerLogProvider(child.id)],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24)
                .clearOfSystemBar(context),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0xFF2E9D8F), Color(0xFF1F6F8B)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF1F6F8B).withValues(alpha: 0.3),
                        blurRadius: 14,
                        offset: const Offset(0, 6)),
                  ],
                ),
                child: Row(
                  children: [
                    const Mascot(size: 66, pose: MascotPose.cheer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              log.weekTotal(today) == 0
                                  ? 'ابدأ من اليوم'
                                  : '${prayersCountText(log.weekTotal(today))} هذا الأسبوع',
                              key: const Key('prayer_week_total'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text('علّم على كل صلاة تصلّيها، ويمكنك تصحيح أمس.',
                              key: const Key('prayer_week_hint'),
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _WeekTable(
                today: today,
                // لونه من بطاقته.
                dayStyle:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                prayerStyle: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800),
                sides: _DayCard.sides,
                head: (p, name) =>
                    Column(children: [EmojiOrText(p.emoji, size: 20), name]),
                row: (day, row) => _DayCard(
                    full: log.fullOn(day.date),
                    editable: day.ago <= 1 && child != null,
                    child: row),
                cell: (day, p) => _PrayerMark(
                  day: day,
                  prayer: p,
                  done: log.done(day.date, p),
                  onTap: day.ago > 1 || child == null
                      ? null
                      : () {
                          Sfx.play(log.done(day.date, p)
                              ? SfxSound.tap
                              : SfxSound.correct);
                          togglePrayer(context, child.id, day.date, p);
                        },
                ),
              ),
            ],
          )),
    );
  }
}

/// يوم في جدول الأسبوع: كم مضى عليه، واسمه («اليوم» و«أمس» ثم أسماء الأيام).
typedef _Day = ({int ago, DateTime date, String name});

/// أسبوع من الصلوات: لكل يوم صف (اليوم أولًا)، ولكل صلاة عمود. واسم اليوم بجوار
/// صلواته، أو فوقها إن كبر الخط فضاق عنه مكانه.
class _WeekTable extends StatelessWidget {
  const _WeekTable({
    required this.today,
    required this.dayStyle,
    required this.prayerStyle,
    required this.head,
    required this.row,
    required this.cell,
    this.sides = 0,
  });

  final DateTime today;
  final TextStyle dayStyle, prayerStyle;
  final Widget Function(Prayer, Widget name) head;
  final Widget Function(_Day, Widget row) row;
  final Widget Function(_Day, Prayer) cell;

  /// ما يتركه [row] على جانبي الصف، فتقف أسماء الصلوات فوق أعمدتها.
  final double sides;

  static const _nameWidth = 66.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final days = <_Day>[
          for (final (ago, d) in PrayerLog.week(today).reversed.indexed)
            (
              ago: ago,
              date: d,
              name: switch (ago) {
                0 => 'اليوم',
                1 => 'أمس',
                _ => _weekdays[d.weekday - 1],
              }
            ),
        ];
        // الأسماء كلها، لا أسماء هذا الأسبوع: فلا يتغيّر شكله من يوم إلى يوم.
        const names = ['اليوم', 'أمس', ..._weekdays];
        final beside =
            roomFor(context, names, dayStyle, _nameWidth) >= nearFull;
        final name = beside
            ? dayStyle.copyWith(
                fontSize: sizeToFit(context, names, dayStyle, _nameWidth))
            : dayStyle;
        final column = (box.maxWidth - 2 * sides - (beside ? _nameWidth : 0)) /
            Prayer.values.length;
        final prayer = prayerStyle.copyWith(
            fontSize: sizeToFit(context, Prayer.values.map((p) => p.label),
                prayerStyle, column - 4));
        Widget line(Widget Function(Prayer) cell, [Widget? name]) =>
            Row(children: [
              if (beside) SizedBox(width: _nameWidth, child: name),
              for (final p in Prayer.values) Expanded(child: cell(p)),
            ]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sides),
              child: line(
                  (p) => Center(child: head(p, Text(p.label, style: prayer)))),
            ),
            const SizedBox(height: 6),
            for (final d in days)
              row(
                d,
                beside
                    ? line((p) => cell(d, p), Text(d.name, style: name))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.name, style: name),
                          line((p) => cell(d, p)),
                        ],
                      ),
              ),
          ],
        );
      });
}

/// بطاقة يوم في صفحة الطفل: بيضاء إن أمكن تصحيحه، وخضراء إن اكتملت صلواته. وما
/// لا يُصحَّح أهدأ لونًا.
class _DayCard extends StatelessWidget {
  const _DayCard(
      {required this.full, required this.editable, required this.child});

  final bool full, editable;
  final Widget child;

  static const _padding = 12.0;
  static const _border = 2.0;
  static const sides = _padding + _border;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: _padding, vertical: 6),
        decoration: BoxDecoration(
          color: full
              ? const Color(0xFFEFF9E9)
              : editable
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: full
                  ? AppColors.leaf
                  : editable
                      ? const Color(0xFFE8D9B8)
                      : const Color(0xFFEFE4CC),
              width: _border),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
              color: AppColors.navy.withValues(alpha: editable ? 1 : 0.8)),
          child: child,
        ),
      );
}

/// علامة صلاة في يومها. و[onTap] لليوم الذي يمكن تصحيحه.
class _PrayerMark extends StatelessWidget {
  const _PrayerMark(
      {required this.day,
      required this.prayer,
      required this.done,
      required this.onTap});

  final _Day day;
  final Prayer prayer;
  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final editable = onTap != null;
    return Semantics(
      container: true,
      label: '${day.name}: ${prayer.label}',
      checked: done,
      button: editable,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: Key('prayer_${PrayerLog.dayKey(day.date)}_${prayer.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(
            child: done
                ? const Icon(Icons.check_circle_rounded,
                    color: AppColors.leaf, size: 30)
                : Icon(
                    editable
                        ? Icons.radio_button_unchecked_rounded
                        : Icons.remove_rounded,
                    color:
                        AppColors.navy.withValues(alpha: editable ? 0.35 : 0.2),
                    size: 28),
          ),
        ),
      ),
    );
  }
}

/// بطاقة الصلوات في تقرير ولي الأمر: أي الصلوات علّم عليها كل يوم.
/// أرقام بلا حكم: لا «من ٣٥» ولا سلاسل، فأيام العذر لا تبدو تقصيرًا.
class PrayerReportCard extends ConsumerWidget {
  const PrayerReportCard({super.key, required this.child});

  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (child.ageYears() < prayerTrackerMinAge) return const SizedBox.shrink();
    final log =
        ref.watch(prayerLogProvider(child.id)).valueOrNull ?? const PrayerLog();
    final today = PrayerClock.now();
    final t = Theme.of(context).textTheme;
    final days = PrayerLog.week(today);
    final week = log.weekTotal(today);
    return Container(
      key: const Key('report_prayers'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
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
            const EmojiOrText('🕌', size: 22),
            const SizedBox(width: 8),
            Expanded(
                child: Text('صلواته',
                    style:
                        t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 12),
          if (week == 0)
            Text(
                'لم يعلّم على صلوات هذا الأسبوع. بطاقة «صلواتي اليوم» في رئيسيته.',
                key: const Key('report_prayers_empty'),
                style: t.bodyMedium)
          else ...[
            Text('آخر سبعة أيام: ${prayersCountText(week)}',
                key: const Key('report_prayers_total'), style: t.titleMedium),
            const SizedBox(height: 12),
            _WeekTable(
              today: today,
              dayStyle: t.labelLarge!,
              prayerStyle: t.labelLarge!.copyWith(fontWeight: FontWeight.w800),
              head: (p, name) => Semantics(
                container: true,
                label:
                    '${p.label}: ${displayDigits(days.where((d) => log.done(d, p)).length)} من ${displayDigits(days.length)} أيام',
                excludeSemantics: true,
                child: name,
              ),
              row: (day, row) => Semantics(
                container: true,
                label:
                    '${day.name}: ${displayDigits(log.countOn(day.date))} من ${displayDigits(Prayer.values.length)} صلوات',
                excludeSemantics: true,
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: row),
              ),
              cell: (day, p) => Center(
                child: Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: log.done(day.date, p)
                        ? AppColors.leaf
                        : const Color(0xFFEFE6D4),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text('لا نجوم على الصلاة في التطبيق؛ كلمة تشجيع منك تصنع العادة.',
              style: t.bodySmall),
        ],
      ),
    );
  }
}
