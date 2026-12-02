import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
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
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        title: const Text('خريطة المنهج'),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('تعذّر تحميل المنهج')),
        data: (d) {
          if (d == null) return const Center(child: Text('لا يوجد منهج بعد'));
          return _MapBody(all: d.all, done: d.done);
        },
      ),
    );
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
            'أنهيت ${toArabicDigits(p.completed)} من ${toArabicDigits(p.total)} حصة',
            key: const Key('course_map_summary'),
            style: const TextStyle(
                color: AppColors.navy,
                fontSize: 20,
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: p.total == 0 ? 0 : p.completed / p.total,
              minHeight: 10,
              backgroundColor: const Color(0xFFEBDDBE),
              color: AppColors.leaf,
            ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = sessions.where((s) => s.isDone(done)).length;
    return Container(
      key: Key('course_unit_$unit'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الوحدة ${toArabicDigits(unit)}: ${sessions.first.unitTitle}',
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '${toArabicDigits(finished)}/${toArabicDigits(sessions.length)}',
                style: TextStyle(color: AppColors.navy.withValues(alpha: 0.6)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final s in sessions)
                _SessionDot(
                  session: s,
                  state: sessionState(s, current, done),
                ),
            ],
          ),
        ],
      ),
    );
  }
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
    return Semantics(
      button: state != SessionState.locked,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          key: Key('course_session_${session.n}'),
          customBorder: const CircleBorder(),
          onTap: state == SessionState.locked
              ? null
              : () async {
                  await context.push('/session/${session.n}');
                  ref.invalidate(courseMapProvider);
                  ref.invalidate(todaySessionProvider);
                },
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: state == SessionState.locked
                  ? Icon(Icons.lock_rounded, size: 20, color: fg)
                  : Text(
                      state == SessionState.done
                          ? '✓'
                          : toArabicDigits(session.n),
                      style: TextStyle(
                          color: fg,
                          fontSize: 20,
                          fontWeight: FontWeight.w800),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
