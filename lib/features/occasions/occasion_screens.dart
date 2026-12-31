import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/lantern_note.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/parent_gate.dart';
import '../../core/widgets/phone_bars.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hijri.dart';
import '../../domain/occasions.dart';

/// مناسبة اليوم للطفل المختار: معتمدة لفئته وغير موقوفة، وإلا null.
final todayOccasionProvider =
    screenData<({Occasion occasion, HijriDate date})?>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return null;
  final band = child.band();
  final paused = ref.watch(pausedOccasionsProvider);
  final all = await ref.watch(allOccasionsProvider.future);
  final h = OccasionCalendar.today(await ref.watch(hijriOffsetProvider.future));
  final o = OccasionCalendar.active([
    for (final o in all)
      if (o.visibleFor(band) && !paused.contains(o.id)) o,
  ], h);
  return o == null ? null : (occasion: o, date: h!);
});

/// ما علّمه الطفل في المناسبات (يبقى على الهاتف).
final occasionLogProvider =
    FutureProvider.family<OccasionLog, int>((ref, childId) async {
  final raw =
      await ref.read(settingsRepositoryProvider).read(OccasionLog.key(childId));
  return OccasionLog.decode(raw,
      year: HijriDate.of(OccasionCalendar.now())?.year ?? 0);
});

/// طابور حفظ لكل حاوية: الضغطات السريعة تُحفظ بالترتيب فلا تمحو إحداها الأخرى.
final _queues = Expando<Future<void>>('occasion_queue');

Future<void> toggleOccasionDeed(
    BuildContext context, int childId, String occasionId, int year, int deed) {
  final container = ProviderScope.containerOf(context, listen: false);
  final settings = container.read(settingsRepositoryProvider);
  final run = (_queues[container] ?? Future<void>.value()).then((_) async {
    final key = OccasionLog.key(childId);
    final log = OccasionLog.decode(await settings.read(key), year: year);
    await settings.write(key, log.toggle(occasionId, year, deed).encode());
    container.invalidate(occasionLogProvider(childId));
  });
  _queues[container] = run.catchError((_) {});
  return run;
}

class _Palette {
  const _Palette(this.a, this.b);

  final Color a;
  final Color b;

  LinearGradient get gradient => LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: [a, b],
      );
}

/// الكلام أبيض من طرف البطاقة إلى طرفها، فلا يفتح أيّ لون منها عن حدّ يُقرأ عليه.
_Palette _paletteOf(String id) => switch (id) {
      'eid_fitr' => const _Palette(Color(0xFF6A3FB5), Color(0xFFC0569E)),
      'dhul_hijjah_10' => const _Palette(Color(0xFF1E7A52), Color(0xFF449A6B)),
      'arafah' => const _Palette(Color(0xFFB0571F), Color(0xFFC2771E)),
      'eid_adha' => const _Palette(Color(0xFF2559A0), Color(0xFF2B908E)),
      'ashura' => const _Palette(Color(0xFF1D3C73), Color(0xFF3A74B5)),
      _ => const _Palette(AppColors.teal, Color(0xFF3D9086)),
    };

/// «أول أيام العيد · 1 شوّال»، و«اليوم 3 من ذي الحجة» للأيام المتتالية.
String _dateLine(Occasion o, HijriDate h) => o.kind == OccasionKind.days
    ? o.dayLine(h)
    : '${o.dayLine(h)} · ${displayDigits(h.day)} ${h.monthName}';

String _deedsTitle(Occasion o) => switch (o.kind) {
      OccasionKind.eid => 'ماذا فعلت في العيد؟',
      OccasionKind.days => 'ماذا فعلت في هذه الأيام؟',
      OccasionKind.day => 'ماذا فعلت في هذا اليوم؟',
    };

/// بطاقة الرئيسية: تظهر في أيام المناسبة فقط، وبعد موافقة المراجع.
class OccasionCard extends ConsumerWidget {
  const OccasionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayOccasionProvider).valueOrNull;
    final child = ref.watch(selectedChildProvider).valueOrNull;
    if (today == null || child == null) return const SizedBox.shrink();
    final o = today.occasion;
    final log = ref.watch(occasionLogProvider(child.id)).valueOrNull ??
        OccasionLog.empty;
    final n = log.countOf(o.id, today.date.year);
    final all = n >= o.deeds.length;
    final p = _paletteOf(o.id);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Tactile(
        tapKey: const Key('open_occasion'),
        color: p.a,
        border: Colors.white.withValues(alpha: 0.85),
        gradient: false,
        padding: EdgeInsets.zero,
        onTap: () => context.push('/occasion/${o.id}'),
        child: Container(
          key: const Key('occasion_card'),
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            gradient: p.gradient,
          ),
          child: Row(
            children: [
              Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                child: EmojiOrText(o.emoji, size: 34),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WholeWords(o.title,
                        key: const Key('occasion_card_title'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800)),
                    Text(_dateLine(o, today.date),
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: all ? AppColors.sun : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: EmojiOrText(
                  all
                      ? '🌟'
                      : '${displayDigits(n)}/${displayDigits(o.deeds.length)}',
                  key: const Key('occasion_card_count'),
                  size: 16,
                  style: TextStyle(color: p.a, fontWeight: FontWeight.w800),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: Colors.white, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}

/// صفحة المناسبة: تعريف قصير، وأحاديثها بنصّها، وأعمال طيبة يعلّم عليها الطفل.
/// [preview] للمراجع: تُفتح المسودات، والعلامات لا تُحفظ.
class OccasionScreen extends ConsumerStatefulWidget {
  const OccasionScreen({super.key, required this.id, this.preview = false});

  final String id;
  final bool preview;

  @override
  ConsumerState<OccasionScreen> createState() => _OccasionScreenState();
}

class _OccasionScreenState extends ConsumerState<OccasionScreen> {
  int _previewMask = 0;
  int _celebrations = 0;

  Widget _message(String text) => Scaffold(
        appBar: AppBar(),
        body: LanternNote(
          text,
          key: const Key('occasion_unavailable'),
          pose: MascotPose.explain,
          sign: Icons.event_busy_rounded,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(allOccasionsProvider);
    final whose = ref.watch(selectedChildProvider);
    final child = whose.valueOrNull;
    final shift = ref.watch(hijriOffsetProvider);
    final offset = shift.valueOrNull;
    final all = list.valueOrNull;
    if (all == null || offset == null || whose.hasError) {
      return Scaffold(
          appBar: AppBar(),
          body: NotYet([list, shift, whose], forParents: widget.preview));
    }
    final o = all.where((x) => x.id == widget.id).firstOrNull;
    if (o == null) return _message('المناسبة غير موجودة');
    final band = child?.band();
    final paused = ref.watch(pausedOccasionsProvider).contains(o.id);
    // المسودات والموقوف لا تُفتح للطفل حتى برابط مباشر.
    if (!widget.preview && (band == null || !o.visibleFor(band) || paused)) {
      return _message('هذه الصفحة غير متاحة الآن');
    }
    final h = OccasionCalendar.today(offset);
    final active = h != null && o.covers(h);
    final year = h?.year ?? 0;
    final log = widget.preview || child == null
        ? OccasionLog.empty
        : ref.watch(occasionLogProvider(child.id)).valueOrNull ??
            OccasionLog.empty;
    bool done(int i) =>
        widget.preview ? _previewMask & (1 << i) != 0 : log.done(o.id, year, i);
    final count = [for (var i = 0; i < o.deeds.length; i++) done(i)]
        .where((d) => d)
        .length;
    final canMark = widget.preview || (active && child != null);
    final p = _paletteOf(o.id);

    void toggle(int i) {
      final was = done(i);
      final completes = !was && count == o.deeds.length - 1;
      Sfx.play(completes
          ? SfxSound.cheer
          : was
              ? SfxSound.tap
              : SfxSound.correct);
      if (completes) setState(() => _celebrations++);
      if (widget.preview) {
        setState(() => _previewMask ^= 1 << i);
      } else {
        toggleOccasionDeed(context, child!.id, o.id, year, i);
      }
    }

    final story = o.story == null
        ? null
        : ref.watch(allStoriesProvider).valueOrNull?.where((s) {
            if (s.id != o.story) return false;
            if (widget.preview) return true;
            return band != null &&
                s.visibleFor(band) &&
                !ref.watch(pausedStoriesProvider).contains(s.id);
          }).firstOrNull;

    const page = Color(0xFFFFF8EE);
    return PhoneBars(
        on: page,
        clock: p.a,
        child: Scaffold(
          backgroundColor: page,
          body: WhenReady(
              data: [
                for (final id in o.hadith) hadithProvider(id),
                if (o.story != null) allStoriesProvider,
                if (!widget.preview && child != null)
                  occasionLogProvider(child.id),
              ],
              child: ConfettiBurst(
                key: ValueKey('occasion_confetti_$_celebrations'),
                play: _celebrations > 0,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _Header(
                          occasion: o, date: active ? h : null, palette: p),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32)
                          .clearOfSystemBar(context),
                      sliver: SliverList.list(
                        children: [
                          if (widget.preview)
                            Container(
                              key: const Key('occasion_preview_note'),
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF0C2),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                o.contentVerified
                                    ? 'معاينة المراجع: معتمدة، وتظهر للأطفال في أيامها. '
                                        'العلامات هنا لا تُحفظ.'
                                    : 'معاينة المراجع: مسودة لا تظهر للأطفال حتى يوافق '
                                        'المراجع الشرعي. العلامات هنا لا تُحفظ.',
                                style:
                                    const TextStyle(fontSize: 15, height: 1.6),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                  color: p.a.withValues(alpha: 0.25)),
                            ),
                            child: Text(o.intro,
                                key: const Key('occasion_intro'),
                                style: const TextStyle(
                                    fontSize: 19,
                                    height: 1.75,
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(height: 18),
                          _SectionTitle('من السنة النبوية', color: p.a),
                          for (final id in o.hadith)
                            _HadithCard(id: id, color: p.a),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                  child: _SectionTitle(_deedsTitle(o),
                                      color: p.a)),
                              Text(
                                  '${displayDigits(count)} من ${displayDigits(o.deeds.length)}',
                                  key: const Key('occasion_count'),
                                  style: TextStyle(
                                      color: p.a,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800)),
                            ],
                          ),
                          if (!canMark)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                'تُفتح هذه الأعمال في أيام المناسبة إن شاء الله.',
                                key: const Key('occasion_closed'),
                                style: TextStyle(
                                    color:
                                        AppColors.navy.withValues(alpha: 0.7),
                                    fontSize: 15),
                              ),
                            ),
                          for (var i = 0; i < o.deeds.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _DeedTile(
                                index: i,
                                deed: o.deeds[i],
                                done: done(i),
                                color: p.a,
                                onTap: canMark ? () => toggle(i) : null,
                              ),
                            ),
                          if (count == o.deeds.length)
                            const PopIn(
                              child: Padding(
                                padding: EdgeInsets.only(top: 4, bottom: 8),
                                child: EmojiText(
                                    'ما شاء الله! فعلت كل هذه الأعمال الطيبة 🌟',
                                    key: Key('occasion_all_done'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: Color(0xFF2E7D32),
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ),
                          if (story != null) ...[
                            const SizedBox(height: 8),
                            Tactile(
                              tapKey: const Key('occasion_story'),
                              color: const Color(0xFF2F5F9E),
                              onTap: () => context.push('/story/${story.id}'),
                              child: Row(
                                children: [
                                  EmojiOrText(story.icon, size: 30),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text('اقرأ قصة: ${story.title}',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                  const Icon(Icons.chevron_right_rounded,
                                      color: Colors.white, size: 30),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            'التاريخ الهجري بتقويم أم القرى، ويعدّله الأهل يومًا '
                            'من قسم الوالدين إن اختلف في بلدكم.',
                            key: const Key('occasion_calendar_note'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppColors.navy.withValues(alpha: 0.72),
                                fontSize: 13,
                                height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ));
  }
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.occasion, required this.date, required this.palette});

  final Occasion occasion;

  /// اليوم الهجري إن كانت المناسبة جارية، وإلا null (معاينة أو رابط قديم).
  final HijriDate? date;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    final o = occasion;
    final d = date;
    return Container(
      decoration: BoxDecoration(
        gradient: palette.gradient,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BackButton(color: Colors.white),
              Row(
                children: [
                  Mascot(
                    size: 104,
                    pose: o.kind == OccasionKind.eid
                        ? MascotPose.cheer
                        : MascotPose.explain,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: WholeWords(o.title,
                                  key: const Key('occasion_title'),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 27,
                                      fontWeight: FontWeight.w800,
                                      height: 1.3)),
                            ),
                            const SizedBox(width: 6),
                            EmojiOrText(o.emoji, size: 30),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          d == null
                              ? _plannedLine(o)
                              : '${_dateLine(o, d)} ${displayDigits(d.year)}',
                          key: const Key('occasion_date'),
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 16,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// موعد المناسبة بالهجري، مثل «1–3 شوّال» أو «9 ذو الحجة».
String _plannedLine(Occasion o) {
  final m = HijriDate.monthNames[o.month - 1];
  return o.from == o.to
      ? '${displayDigits(o.from)} $m'
      : '${displayDigits(o.from)}–${displayDigits(o.to)} $m';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: TextStyle(
                color: color, fontSize: 21, fontWeight: FontWeight.w800)),
      );
}

/// الحديث كما نُسخ من مصدره، مع الراوي والمرجع، ورابط المصدر لولي الأمر.
class _HadithCard extends ConsumerWidget {
  const _HadithCard({required this.id, required this.color});

  final String id;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(hadithProvider(id));
    return Padding(
      key: Key('occasion_hadith_$id'),
      padding: const EdgeInsets.only(bottom: 12),
      child: h.when(
        loading: () => const SizedBox(
            height: 80, child: Center(child: CircularProgressIndicator())),
        error: (_, __) => const SizedBox.shrink(),
        data: (h) => Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.gold, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(h.fromNarrator,
                  style: TextStyle(
                      color: color, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(h.matn,
                  style: const TextStyle(
                      fontSize: 20, height: 1.9, color: AppColors.navy)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(h.reference,
                        style: TextStyle(
                            color: AppColors.navy.withValues(alpha: 0.7),
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                  ),
                  TextButton.icon(
                    key: Key('occasion_source_$id'),
                    onPressed: () => openExternalForParent(context, ref, h.url),
                    icon: const Icon(Icons.lock_outline, size: 16),
                    label: const Text('المصدر'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeedTile extends StatelessWidget {
  const _DeedTile({
    required this.index,
    required this.deed,
    required this.done,
    required this.color,
    required this.onTap,
  });

  final int index;
  final OccasionDeed deed;
  final bool done;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        checked: done,
        label: deed.text,
        child: Opacity(
          opacity: onTap == null && !done ? 0.6 : 1,
          child: Tactile(
            tapKey: Key('occasion_deed_$index'),
            color: done ? const Color(0xFF3E8E6A) : Colors.white,
            border: done ? null : color.withValues(alpha: 0.3),
            gradient: done,
            depth: 4,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: onTap,
            sound: false,
            child: ExcludeSemantics(
              child: Row(
                children: [
                  EmojiOrText(deed.emoji, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(deed.text,
                        style: TextStyle(
                            color: done ? Colors.white : AppColors.navy,
                            fontSize: 18,
                            height: 1.4,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    done ? Icons.check_circle_rounded : Icons.circle_outlined,
                    color: done ? Colors.white : color,
                    size: 30,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// للمراجع الشرعي: كل المناسبات ومسوداتها، ومواعيدها القادمة.
class OccasionsReviewScreen extends ConsumerWidget {
  const OccasionsReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(allOccasionsProvider);
    final offset = ref.watch(hijriOffsetProvider).valueOrNull ?? 0;
    final today = OccasionCalendar.now();
    final h = OccasionCalendar.today(offset, today);
    return Scaffold(
      appBar: AppBar(
          title: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('المناسبات (معاينة المراجع)'))),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(forParents: true),
        // تواريخها بتعديل الأهل من أول ما تظهر.
        data: (all) => WhenReady(
            data: [hijriOffsetProvider],
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32)
                  .clearOfSystemBar(context),
              children: [
                Text(
                  'تظهر كل مناسبة للأطفال من 5 سنوات في أيامها فقط، بعد أن يوافق '
                  'المراجع الشرعي عليها. نصوص الأحاديث من ملفاتها كما نُسخت، '
                  'والتعريف والأعمال هي ما يحتاج المراجعة.'
                  '${h == null ? '' : ' اليوم: ${h.label}.'}',
                  style: const TextStyle(fontSize: 15, height: 1.6),
                ),
                const SizedBox(height: 14),
                for (final o in all)
                  _ReviewTile(
                    occasion: o,
                    dates: _nextDates(o, h, today, offset),
                  ),
              ],
            )),
      ),
    );
  }
}

/// أقرب موعد قادم (أو جارٍ) للمناسبة بالتقويم الميلادي.
({DateTime first, DateTime last, int year})? _nextDates(
    Occasion o, HijriDate? h, DateTime today, int offset) {
  if (h == null) return null;
  final day = DateTime(today.year, today.month, today.day);
  for (final y in [h.year, h.year + 1]) {
    final d = o.datesIn(y, offset: offset);
    if (d != null && !d.last.isBefore(day)) {
      return (first: d.first, last: d.last, year: y);
    }
  }
  return null;
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.occasion, required this.dates});

  final Occasion occasion;
  final ({DateTime first, DateTime last, int year})? dates;

  @override
  Widget build(BuildContext context) {
    final o = occasion;
    final d = dates;
    final p = _paletteOf(o.id);
    final status = Container(
      key: Key('occasion_status_${o.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: o.contentVerified
            ? const Color(0xFFDDF3E4)
            : const Color(0xFFFFE7C2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(o.contentVerified ? 'معتمدة' : 'مسودة',
          style: TextStyle(
              color: o.contentVerified
                  ? const Color(0xFF27752D)
                  : const Color(0xFF9A5B00),
              fontSize: 13,
              fontWeight: FontWeight.w800)),
    );
    // بالخط الكبير تنزل الحالة تحت الكلام، فلا يضيق مكانه بينها وبين الرمز.
    final below = textGrowth(context) > 1.3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tactile(
        tapKey: Key('review_occasion_${o.id}'),
        color: Colors.white,
        border: p.a.withValues(alpha: 0.35),
        gradient: false,
        depth: 4,
        padding: const EdgeInsets.all(14),
        onTap: () => context.push('/parent/occasion/${o.id}'),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
              child: EmojiOrText(o.emoji, size: 30),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WholeWords(o.title,
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                  Text(
                    d == null
                        ? _plannedLine(o)
                        : '${_plannedLine(o)} ${displayDigits(d.year)}: '
                            '${d.first == d.last ? gregorianLabel(d.first) : '${gregorianLabel(d.first)} – ${gregorianLabel(d.last)}'}',
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.75),
                        fontSize: 14,
                        height: 1.5),
                  ),
                  Text(
                    '${displayDigits(o.hadith.length)} ${o.hadith.length == 1 ? 'حديث' : 'أحاديث'} · '
                    '${displayDigits(o.deeds.length)} أعمال',
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.75),
                        fontSize: 13),
                  ),
                  if (below)
                    Padding(
                        padding: const EdgeInsets.only(top: 6), child: status),
                ],
              ),
            ),
            if (!below) ...[const SizedBox(width: 6), status],
          ],
        ),
      ),
    );
  }
}

/// يختار الأهل التاريخ الهجري الصحيح في بلدهم (يوم قبل أو بعد أم القرى).
Future<void> pickHijriOffset(BuildContext context, WidgetRef ref) async {
  final app = ref.app;
  final current = app.read(hijriOffsetProvider).valueOrNull ?? 0;
  final picked = await showDialog<int>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('التاريخ الهجري اليوم في بلدكم'),
      children: [
        for (final o in const [-1, 0, 1])
          if (OccasionCalendar.today(o) case final h?)
            SimpleDialogOption(
              key: Key('hijri_offset_$o'),
              onPressed: () => Navigator.pop(ctx, o),
              child: Row(
                children: [
                  Icon(
                      o == current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(h.label + (o == 0 ? ' (تقويم أم القرى)' : ''),
                        style: const TextStyle(fontSize: 17)),
                  ),
                ],
              ),
            ),
      ],
    ),
  );
  if (picked == null) return;
  await app
      .read(settingsRepositoryProvider)
      .write(OccasionCalendar.settingKey, '$picked');
  app.invalidate(hijriOffsetProvider);
}
