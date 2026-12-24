import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/parent_gate.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hifz_sky.dart';
import 'lantern.dart';
import 'surah_sheet.dart';

/// «سماء حفظي»: الفاتحة وسور جزء عمّ فوانيس معلّقة في سماء الليل. كل يوم تدريب
/// على سورة يزيد نور فانوسها، وحين يسمعها ولي الأمر من طفله غيبًا يضع عليها
/// ختم الحفظ برمزه. كل السور مفتوحة: يتدرّب الطفل على ما شاء متى شاء.
class HifzSkyScreen extends ConsumerWidget {
  const HifzSkyScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, int childId,
      SurahLight light) async {
    final pick = await showSurahSheet(context, light);
    if (pick == null || !context.mounted) return;
    final n = light.surah;
    final lesson = light.dueLesson;
    switch (pick) {
      case SurahAction.listen:
        await context.push('/hifz/$n');
      case SurahAction.recite:
        await context.push('/recite/$n');
      case SurahAction.quiz:
        await context
            .push('/review/quiz/$n${lesson == null ? '' : '?lesson=$lesson'}');
      case SurahAction.seal:
        await _seal(context, ref, childId, light);
        return;
    }
    // تُقرأ السماء بعد العودة إليها، فيرى الطفل نور فانوسه وهو يزيد.
    if (context.mounted) ref.invalidate(hifzSkyProvider(childId));
  }

  Future<void> _seal(BuildContext context, WidgetRef ref, int childId,
      SurahLight light) async {
    final ok = await askParentPin(context, ref,
        reason: 'هل سمعت سورة ${light.name} من طفلك غيبًا؟ '
            'اكتب رمزك لتضع ختم الحفظ.');
    if (!ok || !context.mounted) return;
    await ref.read(hifzRepositoryProvider).seal(childId, light.surah);
    ref.invalidate(hifzSkyProvider(childId));
    ref.read(syncServiceProvider)?.pushChildInBackground(childId);
    if (!context.mounted) return;
    Sfx.play(SfxSound.cheer);
    await showDialog<void>(
        context: context, builder: (_) => _SealParty(light: light));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final sky = child == null
        ? const AsyncValue<HifzSky>.loading()
        : ref.watch(hifzSkyProvider(child.id));
    return Scaffold(
      backgroundColor: NightSky.gradient.colors.last,
      appBar: AppBar(
        // لون أعلى السماء نفسه، فلا يظهر فاصل بين الشريط والسماء.
        backgroundColor: NightSky.gradient.colors.first,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.cream,
        title: const Text('سماء حفظي'),
      ),
      body: NightSky(
        child: sky.when(
          // بعد كل تدريب تُقرأ السماء من جديد: القديمة تبقى حتى تصل الجديدة،
          // فيزيد النور في مكانه ولا تومض الشاشة.
          skipLoadingOnReload: true,
          loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.gold)),
          error: (_, __) => const Center(
              child: Text('تعذّر التحميل',
                  style: TextStyle(color: AppColors.cream, fontSize: 18))),
          data: (s) =>
              _Sky(sky: s, onTap: (l) => _open(context, ref, child!.id, l)),
        ),
      ),
    );
  }
}

class _Sky extends StatelessWidget {
  const _Sky({required this.sky, required this.onTap});

  final HifzSky sky;
  final ValueChanged<SurahLight> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth - 16;
        final big = MediaQuery.textScalerOf(context).scale(10) > 13;
        // 37 سورة: كل هذه الأعداد تترك النبأ وحدها في آخر الصف، تاجًا للجزء.
        final per = w >= 540
            ? 6
            : w >= 320 && !big
                ? 4
                : 3;
        final rest = sky.lights.skip(1).toList();
        final rows = [
          for (var i = 0; i < rest.length; i += per)
            rest.sublist(i, min(i + per, rest.length)),
        ];
        return ListView(
          key: const Key('hifz_page'),
          padding:
              const EdgeInsets.fromLTRB(8, 0, 8, 28).clearOfSystemBar(context),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: _Greeting(sky: sky, onTap: onTap),
            ),
            _LanternRow(
                lights: [sky.lights.first],
                row: 0,
                current: sky.current,
                onTap: onTap),
            const _Divider('جزء عمّ'),
            for (final (i, r) in rows.indexed)
              _LanternRow(
                  lights: r, row: i + 1, current: sky.current, onTap: onTap),
          ],
        );
      });
}

/// الفانوس يشرح السماء أو يشجّع، وتحته سورة اليوم وعدد الأختام.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.sky, required this.onTap});

  final HifzSky sky;
  final ValueChanged<SurahLight> onTap;

  String get _words {
    if (sky.complete) {
      return 'ما شاء الله! كل الفوانيس مختومة: الفاتحة وجزء عمّ كاملًا.';
    }
    final due = sky.lights.where((l) => l.dueLesson != null).toList();
    if (due.length == 1) {
      return 'فانوس سورة ${due.single.name} ينتظر مراجعتك اليوم.';
    }
    if (due.isNotEmpty) {
      return 'فوانيس عليها علامة المراجعة تنتظرك اليوم.';
    }
    if (sky.started == 0) {
      return 'كل سورة هنا فانوس. تدرّب عليها أيامًا فينوّر، ثم سمّعها غيبًا '
          'لأهلك فيضعوا عليه ختم الحفظ.';
    }
    return 'نوّرت ${lanternCount(sky.started)}! '
        'كل يوم تتدرّب فيه على سورة يزيد نورها.';
  }

  @override
  Widget build(BuildContext context) {
    final now = sky.current == null ? null : sky.bySurah(sky.current!);
    return Column(
      children: [
        Row(
          children: [
            Mascot(
                size: 84,
                pose: sky.started == 0 ? MascotPose.explain : MascotPose.cheer,
                interactive: true),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_words,
                    key: const Key('hifz_words'),
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        height: 1.5,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const HifzSeal(size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'أختام الحفظ: ${displayDigits(sky.sealed)} '
                      'من ${displayDigits(sky.lights.length)}',
                      key: const Key('hifz_sealed'),
                      style: const TextStyle(
                          color: AppColors.cream,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  GlossyBar(
                      value: sky.sealed / sky.lights.length, color: hifzGreen),
                ],
              ),
            ),
          ],
        ),
        if (now != null) ...[
          const SizedBox(height: 12),
          Tactile(
            tapKey: const Key('hifz_today'),
            color: AppColors.gold,
            radius: 22,
            depth: 5,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            onTap: () => onTap(now),
            child: Row(
              children: [
                const Icon(Icons.wb_twilight_rounded,
                    color: AppColors.navy, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('سورة اليوم: ${now.name}',
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.navy, size: 28),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child:
          Container(height: 1.5, color: AppColors.gold.withValues(alpha: 0.35)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(title,
                style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
          ),
          line,
        ],
      ),
    );
  }
}

/// حبل واحد عليه فوانيس بأطوال مختلفة. الصف من فانوس واحد فانوسه أكبر.
class _LanternRow extends StatelessWidget {
  const _LanternRow({
    required this.lights,
    required this.row,
    required this.current,
    required this.onTap,
  });

  final List<SurahLight> lights;
  final int row;
  final int? current;
  final ValueChanged<SurahLight> onTap;

  static const _drops = [8.0, 26.0, 14.0, 32.0, 10.0, 22.0];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final cell = w / lights.length;
        final alone = lights.length == 1;
        final lantern = alone ? 78.0 : min(cell * 0.6, 64.0);
        final sag = 14.0 + 7 * (row % 2);
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final tops = <Offset>[];
        for (var i = 0; i < lights.length; i++) {
          final x = rtl ? w - (i + 0.5) * cell : (i + 0.5) * cell;
          final drop =
              alone ? 10.0 : _drops[(i + row * 2 + row ~/ 3) % _drops.length];
          tops.add(Offset(x, _Cord.at(x, w, sag) + drop));
        }
        return CustomPaint(
          painter: _Cord(sag: sag, hooks: tops),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, l) in lights.indexed)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: tops[i].dy, bottom: 6),
                    child: _LanternTile(
                      light: l,
                      lantern: lantern,
                      current: l.surah == current,
                      onTap: () => onTap(l),
                    ),
                  ),
                ),
            ],
          ),
        );
      });
}

class _LanternTile extends StatelessWidget {
  const _LanternTile({
    required this.light,
    required this.lantern,
    required this.current,
    required this.onTap,
  });

  final SurahLight light;
  final double lantern;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: 'سورة ${light.name}، ${ayahCount(light.ayahs)}، ${light.status}'
            '${light.dueLesson == null ? '' : '، حان وقت مراجعتها'}'
            '${current ? '، سورة اليوم' : ''}',
        child: Bouncy(
          child: GestureDetector(
            key: Key('hifz_${light.surah}'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Sfx.play(SfxSound.tap);
              onTap();
            },
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SurahLantern.of(light, width: lantern),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: current
                        ? BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(12))
                        : null,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(light.name,
                          maxLines: 1,
                          style: TextStyle(
                              color: current
                                  ? AppColors.navy
                                  : light.started
                                      ? const Color(0xFFFFE9BE)
                                      : const Color(0xFFB9C2E6),
                              fontSize: lantern > 70 ? 21 : 16,
                              height: 1.4,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// الحبل المتدلي بين طرفي الشاشة، وخيط كل فانوس، وخرز صغير بينها.
class _Cord extends CustomPainter {
  const _Cord({required this.sag, required this.hooks});

  final double sag;

  /// أعلى كل فانوس.
  final List<Offset> hooks;

  static const _top = 8.0;

  /// ارتفاع الحبل عند [x] من عرض [w].
  static double at(double x, double w, double sag) =>
      _top + 4 * sag * (x / w) * (1 - x / w);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cord = Paint()
      ..color = const Color(0xFFCDAE72).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // يمتد إلى حافتي الشاشة (هامش الصفحة 8).
    canvas.drawPath(
        Path()
          ..moveTo(-8, at(-8, w, sag))
          ..quadraticBezierTo(w / 2, 2 * at(w / 2, w, sag) - at(-8, w, sag),
              w + 8, at(w + 8, w, sag)),
        cord);
    for (final h in hooks) {
      canvas.drawLine(Offset(h.dx, at(h.dx, w, sag)), h.translate(0, 3), cord);
    }
    final bead = Paint();
    for (var x = 12.0, i = 0; x < w; x += 22, i++) {
      if (hooks.any((h) => (h.dx - x).abs() < 9)) continue;
      bead.color = i.isEven
          ? const Color(0xFFFFE2A0).withValues(alpha: 0.85)
          : const Color(0xFF9DB1F2).withValues(alpha: 0.7);
      canvas.drawCircle(Offset(x, at(x, w, sag) + 3), 2.6, bead);
    }
  }

  @override
  bool shouldRepaint(_Cord old) => old.sag != sag || old.hooks != hooks;
}

/// لحظة الختم: يكتمل نور الفانوس، ثم ينزل عليه الختم.
class _SealParty extends StatefulWidget {
  const _SealParty({required this.light});

  final SurahLight light;

  @override
  State<_SealParty> createState() => _SealPartyState();
}

class _SealPartyState extends State<_SealParty> {
  late double _glow = widget.light.glow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _glow = 1);
    });
  }

  @override
  Widget build(BuildContext context) => ConfettiBurst(
        child: Center(
          child: SingleChildScrollView(
            child: Dialog(
              backgroundColor: const Color(0xFF1C2A5E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(32),
                  side: const BorderSide(color: AppColors.gold, width: 3)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        SurahLantern(glow: _glow, width: 104),
                        const PositionedDirectional(
                          end: -12,
                          bottom: 6,
                          child: PopIn(delayMs: 700, child: HifzSeal(size: 52)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text('ما شاء الله!',
                        style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 28,
                            fontWeight: FontWeight.w800)),
                    Text('حفظت سورة ${widget.light.name}',
                        key: const Key('hifz_party'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: AppColors.cream,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 18),
                    Tactile(
                      tapKey: const Key('hifz_party_done'),
                      color: AppColors.gold,
                      radius: 26,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 10),
                      onTap: () => Navigator.pop(context),
                      child: const Text('الحمد لله',
                          style: TextStyle(
                              color: AppColors.navy,
                              fontSize: 20,
                              fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// «فانوسًا واحدًا / فانوسين / 3 فوانيس / 11 فانوسًا».
String lanternCount(int n) => switch (n) {
      1 => 'فانوسًا واحدًا',
      2 => 'فانوسين',
      >= 3 && <= 10 => '${displayDigits(n)} فوانيس',
      _ => '${displayDigits(n)} فانوسًا',
    };
