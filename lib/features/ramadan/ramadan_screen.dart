import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/day_watch.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hijri.dart';
import '../../domain/ramadan.dart';

const _night = Color(0xFF1F2A55);
const _moon = Color(0xFFF3C969);

/// أول أيام رمضان: الموعد المتوقع، أو ما اختاره الأهل بعد رؤية الهلال.
final ramadanStartProvider = FutureProvider<DateTime>((ref) async {
  ref.eachDay();
  final v = await ref.watch(settingsRepositoryProvider).read('ramadan_start');
  return Ramadan.effectiveStart(v == null ? null : DateTime.tryParse(v));
});

/// عدد أيام رمضان هذا (29 أو 30) بتقويم أم القرى وتعديل الأهل للتاريخ الهجري.
final ramadanLengthProvider = FutureProvider<int>((ref) async =>
    Ramadan.lengthFor(await ref.watch(ramadanStartProvider.future),
        offset: await ref.watch(hijriOffsetProvider.future)));

/// سجل كل رمضان بسنته الهجرية (في ٢٠٣٠ يبدأ رمضانان في السنة الميلادية نفسها).
String _logKey(int childId, DateTime start) {
  final h = HijriDate.of(start.add(const Duration(days: 14)));
  return 'ramadan_log_${childId}_${h?.year ?? start.year}';
}

final ramadanLogProvider = screenDataFor<RamadanLog, int>((ref, childId) async {
  final start = await ref.watch(ramadanStartProvider.future);
  return RamadanLog.fromJson(await ref
      .watch(settingsRepositoryProvider)
      .read(_logKey(childId, start)));
});

/// بطاقة الرئيسية: عدّ تنازلي قبل رمضان بشهر، ثم «اليوم كذا من رمضان».
class RamadanCard extends ConsumerWidget {
  const RamadanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = ref.watch(ramadanStartProvider).valueOrNull;
    final length = ref.watch(ramadanLengthProvider).valueOrNull;
    if (start == null ||
        length == null ||
        !Ramadan.showCard(start, null, length)) {
      return const SizedBox.shrink();
    }
    final day = Ramadan.dayOf(start, null, length);
    final until = Ramadan.daysUntil(start);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Tactile(
        tapKey: const Key('open_ramadan'),
        color: _night,
        onTap: () => context.push('/ramadan'),
        child: Row(
          children: [
            EmojiOrText('🌙', size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day != null
                        ? 'اليوم ${displayDigits(day)} من رمضان'
                        : _untilText(until),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800),
                  ),
                  Text(
                    day != null
                        ? 'ماذا فعلت من خير اليوم؟'
                        : 'استعدّ لشهر الخير',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: Colors.white, size: 34),
          ],
        ),
      ),
    );
  }
}

String _untilText(int n) => switch (n) {
      <= 0 => 'انتهى رمضان هذا العام، ونلقاه في العام القادم إن شاء الله',
      1 => 'رمضان غدًا إن شاء الله',
      2 => 'بقي يومان على رمضان',
      <= 10 => 'بقي ${displayDigits(n)} أيام على رمضان',
      _ => 'بقي ${displayDigits(n)} يومًا على رمضان',
    };

/// شاشة رمضان: أعمال اليوم، والصيام للكبار، وتقويم الشهر يمتلئ أقمارًا.
class RamadanScreen extends ConsumerStatefulWidget {
  const RamadanScreen({super.key});

  @override
  ConsumerState<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends ConsumerState<RamadanScreen> {
  int? _selected;

  Future<void> _save(int childId, DateTime start, RamadanLog log) async {
    final app = ref.app;
    await app
        .read(settingsRepositoryProvider)
        .write(_logKey(childId, start), log.toJson());
    app.invalidate(ramadanLogProvider(childId));
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final start = ref.watch(ramadanStartProvider).valueOrNull;
    final log = child == null
        ? null
        : ref.watch(ramadanLogProvider(child.id)).valueOrNull;
    final band = child?.band() ?? AgeBand.atfal;
    final canFast = band == AgeBand.nashia || band == AgeBand.murahiqun;
    final length = ref.watch(ramadanLengthProvider).valueOrNull ?? Ramadan.days;
    final today = start == null ? null : Ramadan.dayOf(start, null, length);
    final day = _selected ?? today;
    return Scaffold(
      backgroundColor: _night,
      appBar: AppBar(
        backgroundColor: _night,
        foregroundColor: Colors.white,
        title: const Text('رمضان'),
      ),
      body: WhenReady(
          data: [
            ramadanLengthProvider,
            sectionLessonsProvider((section: 'ramadan', band: band))
          ],
          child: start == null || child == null || log == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32)
                      .clearOfSystemBar(context),
                  children: [
                    if (today == null)
                      _Countdown(until: Ramadan.daysUntil(start))
                    else ...[
                      _DayHeader(day: day!, isToday: day == today, log: log),
                      const SizedBox(height: 14),
                      for (final d in RamadanDeed.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _DeedTile(
                            deed: d,
                            done: log.on(day).contains(d),
                            onTap: () {
                              final next = log.toggle(day, d);
                              if (next.on(day).contains(d)) {
                                Sfx.play(SfxSound.correct);
                              }
                              _save(child.id, start, next);
                            },
                          ),
                        ),
                      if (canFast) ...[
                        const SizedBox(height: 8),
                        _FastPicker(
                          value: log.fasts[day] ?? RamadanFast.none,
                          onChanged: (f) =>
                              _save(child.id, start, log.setFast(day, f)),
                        ),
                      ],
                    ],
                    const SizedBox(height: 20),
                    _MonthGrid(
                      log: log,
                      length: length,
                      today: today,
                      selected: day,
                      onPick: (d) => setState(() => _selected = d),
                    ),
                    if (today != null) ...[
                      const SizedBox(height: 14),
                      _Totals(log: log, canFast: canFast),
                      const SizedBox(height: 20),
                      _Lanterns(log: log, today: today),
                    ],
                    _RamadanLessons(band: band),
                  ],
                )),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.until});

  final int until;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Mascot(size: 150, pose: MascotPose.wave, light: 1),
          const SizedBox(height: 10),
          Text(_untilText(until),
              key: const Key('ramadan_countdown'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: _moon, fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'في رمضان ستجد هنا كل يوم أعمالًا طيبة تختار منها، '
            'وكل يوم تفعل فيه خيرًا يضيء قمرًا في تقويمك.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 17,
                height: 1.7),
          ),
        ],
      );
}

class _DayHeader extends StatelessWidget {
  const _DayHeader(
      {required this.day, required this.isToday, required this.log});

  final int day;
  final bool isToday;
  final RamadanLog log;

  @override
  Widget build(BuildContext context) {
    final n = log.on(day).length;
    return Row(
      children: [
        Mascot(
            size: 96,
            pose: n >= 3 ? MascotPose.clap : MascotPose.point,
            light: 1),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isToday
                    ? 'اليوم ${displayDigits(day)} من رمضان'
                    : 'يوم ${displayDigits(day)} من رمضان',
                key: const Key('ramadan_day'),
                style: const TextStyle(
                    color: _moon, fontSize: 24, fontWeight: FontWeight.w800),
              ),
              Text(
                n == 0
                    ? 'ماذا فعلت من خير؟'
                    : 'ما شاء الله! ${displayDigits(n)} من الأعمال الطيبة',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 16,
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DeedTile extends StatelessWidget {
  const _DeedTile(
      {required this.deed, required this.done, required this.onTap});

  final RamadanDeed deed;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: Key('deed_${deed.name}'),
        color: done ? const Color(0xFF3E8E6A) : const Color(0xFF2E3B70),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            EmojiOrText(deed.emoji, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Text(deed.label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800)),
            ),
            Icon(
              done ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: done ? _moon : Colors.white54,
              size: 32,
            ),
          ],
        ),
      );
}

class _FastPicker extends StatelessWidget {
  const _FastPicker({required this.value, required this.onChanged});

  final RamadanFast value;
  final ValueChanged<RamadanFast> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('صيامي اليوم (كما يرى أهلي)',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ChipWrap(
            children: [
              for (final f in RamadanFast.values)
                ChoiceChip(
                  key: Key('fast_${f.name}'),
                  label: Text(f.label),
                  selected: value == f,
                  onSelected: (_) => onChanged(f),
                ),
            ],
          ),
        ],
      );
}

/// تقويم الشهر: قمر لكل يوم، يضيء بقدر ما فعل الطفل، بلا أي علامة لليوم الفارغ.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.log,
    required this.length,
    required this.today,
    required this.selected,
    required this.onPick,
  });

  final RamadanLog log;
  final int length;
  final int? today;
  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 6,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        children: [
          for (var d = 1; d <= length; d++)
            _MoonCell(
              day: d,
              deeds: log.on(d).length,
              // يختار يومًا مضى ليكمل ما نسيه، ولا يختار أيامًا قادمة.
              onTap: today != null && d <= today! ? () => onPick(d) : null,
              selected: d == selected,
            ),
        ],
      );
}

class _MoonCell extends StatelessWidget {
  const _MoonCell({
    required this.day,
    required this.deeds,
    required this.selected,
    this.onTap,
  });

  final int day;
  final int deeds;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: Key('moon_$day'),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: deeds == 0
                ? Colors.white.withValues(alpha: 0.08)
                : _moon.withValues(alpha: 0.25 + 0.12 * deeds.clamp(0, 6)),
            shape: BoxShape.circle,
            border: Border.all(
                color: selected ? _moon : Colors.transparent, width: 2.5),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: EmojiOrText(
              deeds >= 3 ? '🌕' : displayDigits(day),
              size: deeds >= 3 ? 22 : 15,
              style: TextStyle(
                  color:
                      Colors.white.withValues(alpha: onTap == null ? 0.55 : 1),
                  fontWeight: FontWeight.w800),
            ),
          ),
        ),
      );
}

/// تحدّي الفوانيس: فانوس لكل عشرة أيام، ينوّر بـ7 أيام فيها خير.
class _Lanterns extends StatelessWidget {
  const _Lanterns({required this.log, required this.today});

  final RamadanLog log;
  final int today;

  static const _names = ['العشر الأولى', 'العشر الثانية', 'العشر الأخيرة'];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Text('تحدّي الفوانيس',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
              'نوّر كل فانوس بـ${displayDigits(RamadanLog.lanternDays)} أيام فيها خير',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.75))),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var t = 0; t < 3; t++)
                Expanded(
                  child: Semantics(
                    label: '${_names[t]}: '
                        '${log.lanternLit(t) ? 'الفانوس منوّر' : '${displayDigits(log.activeDaysIn(t))} من ${displayDigits(RamadanLog.lanternDays)} أيام'}',
                    excludeSemantics: true,
                    child: Column(
                      key: Key('lantern_$t'),
                      children: [
                        // فانوس براق نفسه: نايم لحد ما ينوّر، وبيفرح لما ينوّر.
                        Opacity(
                          opacity: log.lanternLit(t)
                              ? 1
                              : (today > t * 10 ? 0.6 : 0.3),
                          child: Image.asset(
                            log.lanternLit(t)
                                ? 'assets/brand/mascot_cheer.png'
                                : 'assets/brand/mascot_sleep.png',
                            height: 64,
                          ),
                        ),
                        Text(_names[t],
                            style: const TextStyle(
                                color: Colors.white, fontSize: 13)),
                        Text(
                          log.lanternLit(t)
                              ? '✨'
                              : '${displayDigits(log.activeDaysIn(t))}/${displayDigits(RamadanLog.lanternDays)}',
                          style: const TextStyle(
                              color: _moon, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
}

/// دروس رمضان (أذكار الصيام والإفطار وآدابه): المعتمدة شرعيًا فقط.
class _RamadanLessons extends ConsumerWidget {
  const _RamadanLessons({required this.band});

  final AgeBand band;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref
            .watch(sectionLessonsProvider((section: 'ramadan', band: band)))
            .valueOrNull
            ?.where((l) => l.contentVerified)
            .toList() ??
        const [];
    if (lessons.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('دروس رمضان',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final l in lessons)
            Card(
              color: Colors.white.withValues(alpha: 0.1),
              child: ListTile(
                key: Key('ramadan_lesson_${l.id}'),
                leading: EmojiOrText(l.icon ?? '🌙', size: 26),
                title: Text(l.title,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.play_arrow_rounded, color: _moon),
                onTap: () => context.push('/lesson/${l.id}'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.log, required this.canFast});

  final RamadanLog log;
  final bool canFast;

  @override
  Widget build(BuildContext context) => Text(
        [
          'أعمالك الطيبة: ${displayDigits(log.totalDeeds)}',
          if (canFast) 'أيام صيامك: ${displayDigits(log.fastDays)}',
        ].join('   •   '),
        key: const Key('ramadan_totals'),
        textAlign: TextAlign.center,
        style: const TextStyle(
            color: _moon, fontSize: 17, fontWeight: FontWeight.w800),
      );
}
