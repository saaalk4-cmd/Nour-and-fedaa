import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../lesson/lesson_backdrop.dart';
import 'journey_lands.dart';
import '../../core/theme/app_theme.dart';
import '../../core/feedback/sfx.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/course_session.dart';

/// خريطة المنهج: رحلة براق عبر سبع أراضٍ مرسومة، لكل وحدة أرض.
/// الحصص المكتملة خضراء، والحالية برتقالية، والقادمة مقفلة حتى يصل إليها الطفل،
/// والفانوس يقفز على الطريق إلى حصة اليوم.
class CourseMapScreen extends ConsumerWidget {
  const CourseMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(courseMapProvider);
    return LessonBackdrop(
        section: 'aqeedah',
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            title: const Text('خريطة المنهج'),
          ),
          body: data.when(
            skipLoadingOnReload: true, // يبقى الطفل حيث كان من الخريطة
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const NotRead(),
            data: (d) {
              if (d == null)
                return const Center(child: Text('لا يوجد منهج بعد'));
              return _MapBody(all: d.all, done: d.done);
            },
          ),
        ));
  }
}

class _MapBody extends ConsumerWidget {
  const _MapBody({required this.all, required this.done});

  final List<CourseSession> all;
  final Set<String> done;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = courseProgress(all, done);
    final units = <int, List<CourseSession>>{};
    for (final s in all) {
      units.putIfAbsent(s.unit, () => []).add(s);
    }
    final here = p.current == null ? null : landForUnit(p.current!.unit);
    // كل الأراضي تُبنى مرة واحدة (لا قائمة كسولة)، فيصل التمرير التلقائي
    // إلى حصة اليوم حتى لو كانت في الأرض السابعة.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const EmojiOrText('🗺️', size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'أنهيت ${displayDigits(p.completed)} من ${displayDigits(p.total)} حصة',
                              key: const Key('course_map_summary'),
                              style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800),
                            ),
                            if (here != null)
                              Text(
                                'أنت الآن في ${here.name}',
                                key: const Key('course_map_here'),
                                style: TextStyle(
                                    color:
                                        AppColors.navy.withValues(alpha: 0.7),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GlossyBar(
                    value: p.total == 0 ? 0 : p.completed / p.total,
                    height: 14,
                    color: AppColors.leaf,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            for (final e in units.entries)
              _UnitBlock(
                unit: e.key,
                sessions: e.value,
                current: p.current,
                done: done,
              ),
            const _JourneyEnd(),
          ],
        ),
      ),
    );
  }
}

/// إزاحة كل حصة عن منتصف الطريق (نسبة من نصف العرض): طريق متعرّج.
const _wave = [0.0, 0.45, 0.7, 0.45, 0.0, -0.45, -0.7, -0.45];

/// وحدة = أرض في رحلة براق: لافتة مرسومة، ثم طريق الحصص على أرضية بلونها.
class _UnitBlock extends ConsumerWidget {
  const _UnitBlock({
    required this.unit,
    required this.sessions,
    required this.current,
    required this.done,
  });

  final int unit;
  final List<CourseSession> sessions;
  final CourseSession? current;
  final Set<String> done;

  static const _step = 96.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final land = landForUnit(unit);
    final states = [for (final s in sessions) sessionState(s, current, done)];
    final finished = sessions.where((s) => s.isDone(done)).length;
    final locked = states.every((s) => s == SessionState.locked);
    final hereAt =
        current == null ? -1 : sessions.indexWhere((s) => s.n == current!.n);
    return Container(
      key: Key('course_unit_$unit'),
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      decoration: BoxDecoration(
        color: land.tint.withValues(alpha: locked ? 0.72 : 1),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LandBanner(
            unit: unit,
            land: land,
            title: sessions.first.unitTitle,
            finished: finished,
            total: sessions.length,
            locked: locked,
            here: hereAt >= 0,
          ),
          LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            Offset at(int i) => Offset(
                w / 2 + _wave[i % _wave.length] * (w / 2 - 60),
                _step / 2 + i * _step);
            final points = [for (var i = 0; i < sessions.length; i++) at(i)];
            // الفانوس يقف بجوار حصة اليوم، في الجهة الأوسع.
            Offset standBy(Offset p) =>
                Offset(p.dx > w / 2 ? p.dx - 130 : p.dx + 46, p.dy - 46);
            return SizedBox(
              height: sessions.length * _step,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                        painter: _PathPainter(points,
                            doneUpTo:
                                sessions.lastIndexWhere((s) => s.isDone(done)),
                            rest: shade(land.tint, -0.2))),
                  ),
                  // زينة الأرض على الجهة الخالية من الطريق.
                  for (var i = 0; i < sessions.length; i++)
                    if (_wave[i % _wave.length] != 0)
                      Positioned(
                        left: w / 2 -
                            _wave[i % _wave.length].sign * (w / 2 - 30) -
                            19,
                        top: points[i].dy - 19,
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: Opacity(
                              opacity: locked ? 0.45 : 1,
                              child: EmojiOrText(
                                  land.props[i % land.props.length],
                                  size: 29),
                            ),
                          ),
                        ),
                      ),
                  for (var i = 0; i < sessions.length; i++)
                    Positioned(
                      left: points[i].dx - 38,
                      top: points[i].dy - 38,
                      child: i == hereAt
                          ? _ScrollIntoView(
                              // حصة اليوم تنبض: «أنا التالية!».
                              child: Breathing(
                              amount: 0.06,
                              child: _SessionDot(
                                  session: sessions[i], state: states[i]),
                            ))
                          : _SessionDot(session: sessions[i], state: states[i]),
                    ),
                  if (hereAt >= 0)
                    Positioned(
                      left: standBy(points[hereAt]).dx,
                      top: standBy(points[hereAt]).dy,
                      child: IgnorePointer(
                        child: _HopIn(
                          id: sessions[hereAt].n,
                          from: (hereAt == 0
                                  ? Offset(w / 2 - 42, -110)
                                  : standBy(points[hereAt - 1])) -
                              standBy(points[hereAt]),
                          child: Mascot(
                              size: 84,
                              pose: states[hereAt] == SessionState.done
                                  ? MascotPose.cheer
                                  : MascotPose.wave),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// لافتة الأرض: رسمة المكان واسمه، ورقم الوحدة وعنوانها، وتقدّم الطفل فيها.
/// الأرض التي لم يصل إليها الطفل بعد باهتة الألوان وعليها قفل.
class _LandBanner extends StatelessWidget {
  const _LandBanner({
    required this.unit,
    required this.land,
    required this.title,
    required this.finished,
    required this.total,
    required this.locked,
    required this.here,
  });

  final int unit;
  final JourneyLand land;
  final String title;
  final int finished;
  final int total;
  final bool locked;
  final bool here;

  static Widget _chip(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.93),
          borderRadius: BorderRadius.circular(30),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final all = finished == total;
    Widget art = Image.asset(land.asset,
        fit: BoxFit.cover, excludeFromSemantics: true, gaplessPlayback: true);
    if (locked) {
      art = ColorFiltered(colorFilter: saturationFilter(0.15), child: art);
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 156),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: here ? Border.all(color: AppColors.gold, width: 3) : null,
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.18),
              blurRadius: 10,
              offset: const Offset(0, 5)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(here ? 21 : 24),
        // الرسمة وراء الكلام، واللافتة تطول له إن كبر.
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(child: ColoredBox(color: land.tint)),
            Positioned.fill(child: art),
            // المقفلة أبهت، والظل فوقها: كان يبهت معها ما يُكتب عليه.
            if (locked)
              Positioned.fill(
                  child:
                      ColoredBox(color: Colors.white.withValues(alpha: 0.15))),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.2, 0.85],
                    colors: [Color(0x000E1630), Color(0xD90E1630)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: _chip(Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const EmojiOrText('📍', size: 15),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(land.name,
                                  style: const TextStyle(
                                      color: AppColors.navy,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ],
                        )),
                      ),
                      const SizedBox(width: 8),
                      _chip(locked
                          ? const EmojiOrText('🔒', size: 17)
                          : all
                              ? const EmojiOrText('🏅', size: 19)
                              : Text(
                                  '${displayDigits(finished)}/${displayDigits(total)}',
                                  style: const TextStyle(
                                      color: AppColors.navy,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800))),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الوحدة ${displayDigits(unit)}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700)),
                          Text(title,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  shadows: [
                                    Shadow(
                                        color: Color(0x66000000), blurRadius: 6)
                                  ])),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// الفانوس يقفز على الطريق من محطة الحصة السابقة إلى حصة اليوم.
/// يقفز مرة واحدة لكل حصة جديدة في كل تشغيل، فلا يتكرر كلما فُتحت الخريطة.
class _HopIn extends StatefulWidget {
  const _HopIn({required this.id, required this.from, required this.child});

  final int id;
  final Offset from;
  final Widget child;

  static final _hopped = <int>{};

  @override
  State<_HopIn> createState() => _HopInState();
}

class _HopInState extends State<_HopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!Mascot.animate || reduce || _HopIn._hopped.contains(widget.id)) {
      _c.value = 1;
    } else {
      _HopIn._hopped.add(widget.id);
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          // ينتظر حتى تصل الخريطة إلى حصة اليوم، ثم يقفز ثلاث قفزات.
          final t = const Interval(0.35, 1, curve: Curves.easeInOut)
              .transform(_c.value);
          final hop = sin(t * pi * 3).abs() * 22;
          return Transform.translate(
              offset: widget.from * (1 - t) + Offset(0, -hop), child: child);
        },
      );
}

/// خط النهاية بعد آخر أرض.
class _JourneyEnd extends StatelessWidget {
  const _JourneyEnd();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Column(
          children: [
            const EmojiOrText('🏁', size: 40),
            const SizedBox(height: 4),
            Text('خط النهاية',
                style: TextStyle(
                    color: AppColors.navy.withValues(alpha: 0.75),
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

/// يمرّر الخريطة تلقائيًا إلى حصة اليوم عند فتحها.
class _ScrollIntoView extends StatefulWidget {
  const _ScrollIntoView({required this.child});
  final Widget child;

  @override
  State<_ScrollIntoView> createState() => _ScrollIntoViewState();
}

class _ScrollIntoViewState extends State<_ScrollIntoView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// الطريق: نقاط منحنية، الجزء المقطوع أخضر والباقي رمادي.
class _PathPainter extends CustomPainter {
  _PathPainter(this.points, {required this.doneUpTo, required this.rest});

  final List<Offset> points;
  final int doneUpTo;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i + 1 < points.length; i++) {
      final a = points[i], b = points[i + 1];
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, (a.dy + b.dy) / 2, b.dx, (a.dy + b.dy) / 2, b.dx, b.dy);
      final paint = Paint()
        ..color = i < doneUpTo ? AppColors.leaf : rest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 22) {
          canvas.drawPath(m.extractPath(d, min(d + 10, m.length)), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.points != points || old.doneUpTo != doneUpTo || old.rest != rest;
}

class _SessionDot extends ConsumerWidget {
  const _SessionDot({required this.session, required this.state});

  final CourseSession session;
  final SessionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (bg, fg) = switch (state) {
      SessionState.done => (AppColors.leaf, Colors.white),
      SessionState.current => (AppColors.terracotta, Colors.white),
      SessionState.locked => (const Color(0xFFE6E1D8), AppColors.locked),
    };
    final label = switch (state) {
      SessionState.done => 'الحصة ${session.n}، مكتملة',
      SessionState.current => 'الحصة ${session.n}، الحالية',
      SessionState.locked => 'الحصة ${session.n}، مقفلة',
    };
    final size = state == SessionState.current ? 76.0 : 64.0;
    final lip = shade(bg, -0.16);
    final VoidCallback? open = state == SessionState.locked
        ? null
        : () async {
            Sfx.play(SfxSound.tap);
            await context.push('/session/${session.n}');
            if (!context.mounted) return;
            ref.invalidate(courseMapProvider);
            ref.invalidate(todaySessionProvider);
          };
    return Semantics(
      button: state != SessionState.locked,
      label: label,
      excludeSemantics: true,
      onTap: open,
      child: SizedBox(
        width: 76,
        height: 82,
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: lip, offset: const Offset(0, 6)),
                if (state == SessionState.current)
                  BoxShadow(
                      color: AppColors.terracotta.withValues(alpha: 0.35),
                      blurRadius: 18,
                      spreadRadius: 4),
              ],
            ),
            child: Material(
              color: bg,
              shape: CircleBorder(
                  side: BorderSide(color: shade(bg, 0.12), width: 2)),
              child: InkWell(
                key: Key('course_session_${session.n}'),
                customBorder: const CircleBorder(),
                onTap: open,
                child: Center(
                  child: state == SessionState.locked
                      ? Icon(Icons.lock_rounded, size: 24, color: fg)
                      : state == SessionState.done
                          ? Icon(Icons.check_rounded, size: 34, color: fg)
                          : Text(displayDigits(session.n),
                              style: TextStyle(
                                  color: fg,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
