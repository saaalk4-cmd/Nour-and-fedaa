import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../lesson/lesson_backdrop.dart';
import '../../core/theme/app_theme.dart';
import '../../core/feedback/sfx.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/course_session.dart';

/// خريطة المنهج: كل حصص السنة مقسّمة على الوحدات.
/// المكتملة خضراء، والحالية برتقالية، والقادمة مقفلة حتى يصل إليها الطفل.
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
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Center(child: Text('تعذّر تحميل المنهج')),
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
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(
            'أنهيت ${displayDigits(p.completed)} من ${displayDigits(p.total)} حصة',
            key: const Key('course_map_summary'),
            style: const TextStyle(
                color: AppColors.navy,
                fontSize: 20,
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          AnimatedBar(
            value: p.total == 0 ? 0 : p.completed / p.total,
            minHeight: 10,
            color: AppColors.leaf,
          ),
          const SizedBox(height: 20),
          for (final e in units.entries)
            _UnitBlock(
              unit: e.key,
              sessions: e.value,
              current: p.current,
              done: done,
            ),
        ],
      ),
    );
  }
}

/// إزاحة كل حصة عن منتصف الطريق (نسبة من نصف العرض): طريق متعرّج.
const _wave = [0.0, 0.45, 0.7, 0.45, 0.0, -0.45, -0.7, -0.45];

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
    final finished = sessions.where((s) => s.isDone(done)).length;
    final all = finished == sessions.length;
    return Column(
      key: Key('course_unit_$unit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              all ? AppColors.leaf : AppColors.navy,
              shade(all ? AppColors.leaf : AppColors.navy, 0.1),
            ]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الوحدة ${displayDigits(unit)}',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                    Text(sessions.first.unitTitle,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              Text(
                all
                    ? '🏅'
                    : '${displayDigits(finished)}/${displayDigits(sessions.length)}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          Offset at(int i) => Offset(
              w / 2 + _wave[i % _wave.length] * (w / 2 - 60),
              _step / 2 + i * _step);
          final points = [for (var i = 0; i < sessions.length; i++) at(i)];
          return SizedBox(
            height: sessions.length * _step,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                      painter: _PathPainter(points,
                          doneUpTo:
                              sessions.lastIndexWhere((s) => s.isDone(done)))),
                ),
                for (var i = 0; i < sessions.length; i++) ...[
                  Positioned(
                    left: points[i].dx - 38,
                    top: points[i].dy - 38,
                    child: sessionState(sessions[i], current, done) ==
                            SessionState.current
                        ? _ScrollIntoView(
                            child: _SessionDot(
                                session: sessions[i],
                                state: SessionState.current))
                        : _SessionDot(
                            session: sessions[i],
                            state: sessionState(sessions[i], current, done),
                          ),
                  ),
                  if (sessionState(sessions[i], current, done) ==
                      SessionState.current)
                    Positioned(
                      // الفانوس يقف بجوار حصة اليوم، في الجهة الأوسع.
                      left: points[i].dx > w / 2
                          ? points[i].dx - 130
                          : points[i].dx + 46,
                      top: points[i].dy - 46,
                      child: const IgnorePointer(
                          child: Mascot(size: 84, pose: MascotPose.wave)),
                    ),
                ],
              ],
            ),
          );
        }),
        const SizedBox(height: 16),
      ],
    );
  }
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
  _PathPainter(this.points, {required this.doneUpTo});

  final List<Offset> points;
  final int doneUpTo;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i + 1 < points.length; i++) {
      final a = points[i], b = points[i + 1];
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, (a.dy + b.dy) / 2, b.dx, (a.dy + b.dy) / 2, b.dx, b.dy);
      final paint = Paint()
        ..color = i < doneUpTo ? AppColors.leaf : const Color(0xFFDCD3C0)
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
      old.points != points || old.doneUpTo != doneUpTo;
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
      SessionState.locked => (const Color(0xFFE6E1D8), const Color(0xFF9A9486)),
    };
    final label = switch (state) {
      SessionState.done => 'الحصة ${session.n}، مكتملة',
      SessionState.current => 'الحصة ${session.n}، الحالية',
      SessionState.locked => 'الحصة ${session.n}، مقفلة',
    };
    final size = state == SessionState.current ? 76.0 : 64.0;
    final lip = shade(bg, -0.16);
    return Semantics(
      button: state != SessionState.locked,
      label: label,
      excludeSemantics: true,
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
                onTap: state == SessionState.locked
                    ? null
                    : () async {
                        Sfx.play(SfxSound.tap);
                        await context.push('/session/${session.n}');
                        ref.invalidate(courseMapProvider);
                        ref.invalidate(todaySessionProvider);
                      },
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
