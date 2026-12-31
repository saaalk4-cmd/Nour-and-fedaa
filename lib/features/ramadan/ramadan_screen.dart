import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/day_watch.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/night_tile.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hijri.dart';
import '../../domain/ramadan.dart';
import '../hifz/lantern.dart';
import '../listening/moon.dart';
import 'garland.dart';

const _night = Color(0xFF1F2A55);
const _card = Color(0xFF2E3B70);
const _moon = Color(0xFFF3C969);
const _words = Color(0xFFFFE9BE);

const _tens = ['العشر الأولى', 'العشر الثانية', 'العشر الأخيرة'];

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
      child: NightTile(
        tapKey: const Key('open_ramadan'),
        color: _night,
        onTap: () => context.push('/ramadan'),
        picture: const _DoorPicture(),
        // أقصر مما في صفحته، ليكفيه سطر أو سطران.
        title: day != null
            ? 'اليوم ${displayDigits(day)} من رمضان'
            : until == 1
                ? 'رمضان غدًا\nإن شاء الله'
                : 'رمضان بعد ${dayCount(until)}',
        line: day != null ? 'ماذا فعلت من خير اليوم؟' : 'استعدّ لشهر الخير',
      ),
    );
  }
}

/// هلال يتدلى منه فانوس.
class _DoorPicture extends StatelessWidget {
  const _DoorPicture();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 58,
        height: 58,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
                child: FittedBox(child: EmojiOrText('🌙', size: 44))),
            Positioned(
                left: 6, top: 16, child: SurahLantern(glow: 1, width: 22)),
          ],
        ),
      );
}

/// بمسافات لا ينكسر السطر عندها، فلا تنقسم العبارة.
const _inshaAllah = 'إن\u00A0شاء\u00A0الله';

String _untilText(int n) => switch (n) {
      <= 0 => 'انتهى رمضان هذا العام، ونلقاه في العام القادم $_inshaAllah',
      1 => 'رمضان غدًا $_inshaAllah',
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

  /// كم مرة فرح الفانوس منذ اختير اليوم: حين تكتمل أعماله، أو يضيء بها فانوس.
  var _parties = 0;

  /// فانوس العشر الذي أضاء الآن.
  int? _lit;
  final _page = ScrollController();

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _toggle(
      int childId, DateTime start, RamadanLog log, int day, RamadanDeed deed) {
    final next = log.toggle(day, deed);
    final ten = (day - 1) ~/ 10;
    final lit = next.lanternLit(ten) && !log.lanternLit(ten);
    if (lit || next.on(day).length == RamadanDeed.values.length) {
      Sfx.play(SfxSound.cheer);
      setState(() {
        _parties++;
        _lit = lit ? ten : null;
      });
      _toTop();
    } else if (next.on(day).contains(deed)) {
      Sfx.play(SfxSound.correct);
    }
    _save(childId, start, next);
  }

  void _pick(int? day) {
    setState(() {
      _selected = day;
      _parties = 0;
      _lit = null;
    });
    _toTop();
  }

  /// أول الصفحة: الفانوس، واليوم المختار وأعماله.
  void _toTop() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _page.jumpTo(0);
    } else {
      _page.animateTo(0,
          duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
    }
  }

  Future<void> _save(int childId, DateTime start, RamadanLog log) async {
    final app = ref.app;
    await app
        .read(settingsRepositoryProvider)
        .write(_logKey(childId, start), log.toJson());
    app.invalidate(ramadanLogProvider(childId));
  }

  @override
  Widget build(BuildContext context) {
    final whose = ref.watch(selectedChildProvider);
    final child = whose.valueOrNull;
    final from = ref.watch(ramadanStartProvider);
    final start = from.valueOrNull;
    final kept = child == null
        ? const AsyncValue<RamadanLog>.loading()
        : ref.watch(ramadanLogProvider(child.id));
    final log = kept.valueOrNull;
    final band = child?.band() ?? AgeBand.atfal;
    final canFast = band == AgeBand.nashia || band == AgeBand.murahiqun;
    final length = ref.watch(ramadanLengthProvider).valueOrNull ?? Ramadan.days;
    final today = start == null ? null : Ramadan.dayOf(start, null, length);
    final day = _selected ?? today;
    return Scaffold(
      backgroundColor: AppColors.navy,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: AppColors.navy.withValues(alpha: 0),
        foregroundColor: Colors.white,
        title: const Text('رمضان'),
      ),
      body: NightSky(
        // نجوم الصفحة في زينتها، فتصعد معها ولا يمرّ تحتها كلام.
        words: const Rect.fromLTRB(0, 0, 1, 1),
        child: SafeArea(
          bottom: false,
          child: WhenReady(
              data: [
                ramadanLengthProvider,
                sectionLessonsProvider((section: 'ramadan', band: band))
              ],
              child: start == null || child == null || log == null
                  ? NotYet([whose, from, kept], night: true)
                  : ListView(
                      controller: _page,
                      padding: const EdgeInsets.only(bottom: 28)
                          .clearOfSystemBar(context),
                      children: [
                        const Garland(),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              if (today == null)
                                _Countdown(until: Ramadan.daysUntil(start))
                              else ...[
                                _DayHeader(
                                    day: day!,
                                    log: log,
                                    parties: _parties,
                                    lit: _lit,
                                    back: day == today
                                        ? null
                                        : () => _pick(null)),
                                for (final d in RamadanDeed.values)
                                  _DeedTile(
                                    deed: d,
                                    done: log.on(day).contains(d),
                                    onTap: () =>
                                        _toggle(child.id, start, log, day, d),
                                  ),
                                if (canFast)
                                  _FastPicker(
                                    day: day == today ? null : day,
                                    value: log.fasts[day] ?? RamadanFast.none,
                                    onChanged: (f) => _save(
                                        child.id, start, log.setFast(day, f)),
                                  ),
                              ],
                              _Month(
                                log: log,
                                length: length,
                                today: today,
                                selected: day,
                                onPick: (d) => _pick(d == today ? null : d),
                                canFast: canFast,
                              ),
                              if (today != null) _Lanterns(log: log),
                              _RamadanLessons(band: band),
                            ],
                          ),
                        ),
                      ],
                    )),
        ),
      ),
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
      {required this.day,
      required this.log,
      required this.parties,
      required this.lit,
      required this.back});

  final int day;
  final RamadanLog log;

  /// كل مرة تزيد يفرح الفانوس.
  final int parties;

  /// فانوس العشر الذي أضاء الآن.
  final int? lit;

  /// العودة إلى اليوم، من يوم مضى.
  final VoidCallback? back;

  @override
  Widget build(BuildContext context) {
    final n = log.on(day).length;
    final lantern = Mascot(
        size: 108,
        pose: lit != null || n == RamadanDeed.values.length
            ? MascotPose.cheer
            : n >= 3
                ? MascotPose.clap
                : MascotPose.explain,
        light: 1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          parties == 0
              ? lantern
              : ConfettiBurst(key: ValueKey(parties), child: lantern),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  back == null
                      ? 'اليوم ${displayDigits(day)} من رمضان'
                      : 'يوم ${displayDigits(day)} من رمضان',
                  key: const Key('ramadan_day'),
                  style: const TextStyle(
                      color: _moon,
                      fontSize: 25,
                      height: 1.35,
                      fontWeight: FontWeight.w800),
                ),
                Text(
                  n == 0
                      ? 'ماذا فعلت من خير؟'
                      : 'ما شاء الله! ${displayDigits(n)} من الأعمال الطيبة',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.w700),
                ),
                if (lit case final ten?)
                  Text('أضاء فانوس ${_tens[ten]}!',
                      style: const TextStyle(
                          color: _words,
                          fontSize: 17,
                          height: 1.5,
                          fontWeight: FontWeight.w800)),
                if (back != null)
                  TextButton.icon(
                    key: const Key('ramadan_today'),
                    onPressed: back,
                    style: TextButton.styleFrom(
                        foregroundColor: _moon, padding: EdgeInsets.zero),
                    icon: const Icon(Icons.today_rounded),
                    label: const Text('العودة إلى اليوم',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        ],
      ),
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
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          checked: done,
          child: Tactile(
            tapKey: Key('deed_${deed.name}'),
            color: done ? const Color(0xFF24724F) : _card,
            border: done ? _moon : null,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            // للعمل صوته: انظر _toggle.
            sound: done,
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
                  color: done ? _words : Colors.white54,
                  size: 32,
                ),
              ],
            ),
          ),
        ),
      );
}

/// بطاقة من الليل، لها عنوان وسطر.
class _NightCard extends StatelessWidget {
  const _NightCard({required this.title, this.line, required this.child});

  final String title;
  final String? line;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2B5C),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: _moon.withValues(alpha: 0.35), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style: const TextStyle(
                    color: _words, fontSize: 20, fontWeight: FontWeight.w800)),
            if (line case final line?)
              Text(line,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class _FastPicker extends StatelessWidget {
  const _FastPicker(
      {required this.day, required this.value, required this.onChanged});

  /// يوم مضى، أو null لليوم.
  final int? day;
  final RamadanFast value;
  final ValueChanged<RamadanFast> onChanged;

  @override
  Widget build(BuildContext context) => _NightCard(
        title: '${switch (day) {
          null => 'صيامي اليوم',
          final day => 'صيامي في يوم ${displayDigits(day)}',
        }} (كما يرى أهلي)',
        child: ChipWrap(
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
      );
}

/// أقمار الشهر: قمر لكل يوم، يضيء بقدر ما فعل الطفل، بلا أي علامة لوم على اليوم
/// الفارغ. وتحتها ما جمعه.
class _Month extends StatelessWidget {
  const _Month({
    required this.log,
    required this.length,
    required this.today,
    required this.selected,
    required this.onPick,
    required this.canFast,
  });

  final RamadanLog log;
  final int length;
  final int? today;
  final int? selected;
  final ValueChanged<int> onPick;
  final bool canFast;

  @override
  Widget build(BuildContext context) => _NightCard(
        title: 'أقمار رمضان',
        line: 'لكل يوم فيه خير قمر، وكلما زاد الخير زاد نوره.',
        child: Column(
          children: [
            LayoutBuilder(
              builder: (_, box) => GridView.count(
                // على التابلت كل صف عشرة أيام: أيام فانوس واحد.
                crossAxisCount: box.maxWidth > 480 ? 10 : 6,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                children: [
                  for (var d = 1; d <= length; d++)
                    _MoonCell(
                      day: d,
                      deeds: log.on(d).length,
                      // يختار يومًا مضى ليكمل ما نسيه، ولا يختار أيامًا قادمة.
                      onTap:
                          today != null && d <= today! ? () => onPick(d) : null,
                      selected: d == selected,
                    ),
                ],
              ),
            ),
            if (today != null) ...[
              const SizedBox(height: 12),
              _Totals(log: log, canFast: canFast),
            ],
          ],
        ),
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
  Widget build(BuildContext context) {
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: selected,
      label: 'يوم ${displayDigits(day)}'
          '${deeds > 0 ? '، ${displayDigits(deeds)} من الأعمال الطيبة' : ''}',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('moon_$day'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: selected ? _words : Colors.transparent, width: 2),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: deeds / RamadanDeed.values.length),
            duration: Duration(milliseconds: calm ? 0 : 600),
            builder: (_, light, number) => light == 0
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.08),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    child: number,
                  )
                : CustomPaint(
                    painter: MoonPainter(light: light), child: number),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    displayDigits(day),
                    style: TextStyle(
                        color: deeds > 0
                            ? AppColors.navy
                            : Colors.white
                                .withValues(alpha: onTap == null ? 0.6 : 1),
                        fontSize: 16,
                        height: 1.2,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// تحدّي الفوانيس: فانوس لكل عشرة أيام، يزيد نوره مع كل يوم فيه خير، ويكتمل
/// بـ7 أيام.
class _Lanterns extends StatelessWidget {
  const _Lanterns({required this.log});

  final RamadanLog log;

  @override
  Widget build(BuildContext context) => _NightCard(
        title: 'تحدّي الفوانيس',
        line: 'نوّر كل فانوس بـ${displayDigits(RamadanLog.lanternDays)} أيام '
            'فيها خير',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (ten, name) in _tens.indexed)
              Expanded(
                child: Semantics(
                  label: '$name: '
                      '${log.lanternLit(ten) ? 'الفانوس منوّر' : '${_days(ten)} أيام'}',
                  excludeSemantics: true,
                  child: Column(
                    key: Key('lantern_$ten'),
                    children: [
                      SurahLantern(glow: _glow(ten), width: 52),
                      const SizedBox(height: 4),
                      Text(name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                      log.lanternLit(ten)
                          ? const Icon(Icons.check_circle_rounded,
                              color: _moon, size: 24)
                          : Text(_days(ten),
                              style: const TextStyle(
                                  color: _moon,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );

  String _days(int ten) => '${displayDigits(log.activeDaysIn(ten))} من '
      '${displayDigits(RamadanLog.lanternDays)}';

  /// أول يوم يوقده، ثم يزيد كل يوم حتى يكتمل.
  double _glow(int ten) {
    final days = log.activeDaysIn(ten).clamp(0, RamadanLog.lanternDays);
    return days == 0
        ? 0
        : 1 -
            0.7 *
                (RamadanLog.lanternDays - days) /
                (RamadanLog.lanternDays - 1);
  }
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Text('دروس رمضان',
              style: TextStyle(
                  color: _words, fontSize: 20, fontWeight: FontWeight.w800)),
        ),
        for (final l in lessons)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tactile(
              tapKey: Key('ramadan_lesson_${l.id}'),
              color: _card,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: () => context.push('/lesson/${l.id}'),
              child: Row(
                children: [
                  EmojiOrText(l.icon ?? '🌙', size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(l.title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                  ),
                  const Icon(Icons.play_circle_fill_rounded,
                      color: _moon, size: 32),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.log, required this.canFast});

  final RamadanLog log;
  final bool canFast;

  @override
  Widget build(BuildContext context) => Wrap(
        key: const Key('ramadan_totals'),
        alignment: WrapAlignment.center,
        spacing: 22,
        children: [
          for (final total in [
            'أعمالك الطيبة: ${displayDigits(log.totalDeeds)}',
            if (canFast) 'أيام صيامك: ${displayDigits(log.fastDays)}',
          ])
            Text(total,
                style: const TextStyle(
                    color: _moon, fontSize: 17, fontWeight: FontWeight.w800)),
        ],
      );
}
