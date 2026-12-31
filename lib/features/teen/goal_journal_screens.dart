import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/pick_list.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/my_goal.dart';
import '../../domain/tadabbur.dart';
import '../recite/recite_screen.dart' show reciteSurahsProvider;

/// يتيح تثبيت «اليوم» في الاختبارات.
DateTime Function() goalNow = DateTime.now;

String goalKey(int childId) => 'goal_$childId';
String tadabburKey(int childId) => 'tadabbur_$childId';

/// هدف الشهر الحالي للطفل المختار (null إن لم يختر بعد هذا الشهر).
/// يُعاد مع كل درس وكل يوم (تتجدّد معهما بيانات الطفل): فقد يكتمل، أو ينتهي شهره.
final myGoalProvider = screenData<MonthlyGoal?>((ref) async {
  final id = (await ref.watch(selectedChildProvider.future))?.id;
  if (id == null) return null;
  final g = MonthlyGoal.decode(
      await ref.watch(settingsRepositoryProvider).read(goalKey(id)));
  return g != null && g.isFor(goalNow()) ? g : null;
});

/// تقدّم الهدف: يُحسب من الدروس المكتملة والأيام النشطة على الجهاز.
final myGoalProgressProvider = screenData<int>((ref) async {
  final goal = await ref.watch(myGoalProvider.future);
  final id = ref.watch(selectedChildIdProvider);
  if (goal == null || id == null) return 0;
  if (goal.kind == GoalKind.custom) return goal.checks.length;
  final done = goal.kind == GoalKind.lessons
      ? await ref.watch(progressRepositoryProvider).completed(id)
      : const <(String, DateTime?)>[];
  final days = goal.kind == GoalKind.days
      ? await ref
          .watch(usageRepositoryProvider)
          .lastDays(id, 31, now: goalNow())
      : const <(DateTime, int)>[];
  return goal.progress(
    completedAt: done.map((d) => d.$2),
    activeDays: [
      for (final (d, s) in days)
        if (s > 0) d
    ],
  );
});

final tadabburProvider = screenData<TadabburNotebook>((ref) async {
  final id = ref.watch(selectedChildIdProvider);
  if (id == null) return const TadabburNotebook([]);
  return TadabburNotebook.decode(
      await ref.watch(settingsRepositoryProvider).read(tadabburKey(id)));
});

const _ink = Color(0xFF3A4A7A);

/// بطاقتا «هدفي» و«دفتر تدبّر» في رئيسية المراهقين.
class TeenGrowthCards extends ConsumerWidget {
  const TeenGrowthCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(myGoalProvider).valueOrNull;
    final progress = ref.watch(myGoalProgressProvider).valueOrNull ?? 0;
    final notes = ref.watch(tadabburProvider).valueOrNull?.entries.length ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _MiniCard(
              tapKey: const Key('open_goal'),
              emoji: '🎯',
              title: 'هدفي',
              line: goal == null
                  ? 'اختر هدف الشهر'
                  : '${displayDigits(progress.clamp(0, goal.target))} من ${displayDigits(goal.target)}',
              hasBar: goal != null,
              progress: goal == null ? null : progress / goal.target,
              onTap: () => context.push('/goal'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MiniCard(
              tapKey: const Key('open_tadabbur'),
              emoji: '📓',
              title: 'دفتر تدبّر',
              line: notes == 0
                  ? 'اكتب أول خاطرة'
                  : counted(notes, 'خاطرة واحدة', 'خاطرتان', 'خواطر', 'خاطرة'),
              hasBar: goal != null,
              onTap: () => context.push('/tadabbur'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.tapKey,
    required this.emoji,
    required this.title,
    required this.line,
    required this.onTap,
    required this.hasBar,
    this.progress,
  });

  final Key tapKey;
  final String emoji;
  final String title;
  final String line;
  final VoidCallback onTap;

  /// في البطاقتين مكان شريط، فتبقيان بطول واحد.
  final bool hasBar;
  final double? progress;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: tapKey,
        color: AppColors.cream,
        gradient: false,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EmojiOrText(emoji, size: 28),
              const SizedBox(height: 4),
              Text(title,
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 19,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(line,
                  style: TextStyle(
                      color: AppColors.navy.withValues(alpha: 0.7),
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              if (hasBar)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: progress == null
                      ? const SizedBox(height: 10)
                      : GlossyBar(value: progress!, height: 10),
                ),
            ],
          ),
        ),
      );
}

/// «هدفي»: يختار المراهق هدف شهره بنفسه، ويرى تقدّمه.
class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key});

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> {
  bool _editing = false;
  GoalKind _kind = GoalKind.lessons;
  int _target = 12;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save(MonthlyGoal g) async {
    final app = ref.app;
    final id = app.read(selectedChildIdProvider);
    if (id == null) return;
    await app.read(settingsRepositoryProvider).write(goalKey(id), g.encode());
    app.invalidate(myGoalProvider);
  }

  Future<void> _create() async {
    final text = _text.text.trim();
    if (_kind == GoalKind.custom && text.isEmpty) return;
    await _save(MonthlyGoal(
      kind: _kind,
      target: _target,
      month: monthKey(goalNow()),
      text: _kind == GoalKind.custom ? text : null,
    ));
    if (mounted) setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final goal = ref.watch(myGoalProvider);
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.cream,
        title: const Text('هدفي'),
      ),
      body: WhenReady(
          data: [myGoalProgressProvider],
          child: goal.when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const NotRead(night: true),
            data: (g) => g == null || _editing ? _picker() : _current(g),
          )),
    );
  }

  Widget _current(MonthlyGoal g) {
    final progress = ref.watch(myGoalProgressProvider).valueOrNull ?? 0;
    final done = progress >= g.target;
    final today = goalNow();
    return ListView(
      padding: const EdgeInsets.all(20).clearOfSystemBar(context),
      children: [
        const Text('هدف هذا الشهر',
            style: TextStyle(
                color: AppColors.gold,
                fontSize: 18,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(g.title,
            key: const Key('goal_title'),
            style: const TextStyle(
                color: AppColors.cream,
                fontSize: 26,
                height: 1.4,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        GlossyBar(
            value: progress / g.target,
            color: AppColors.gold,
            track: AppColors.trackOnDark),
        const SizedBox(height: 10),
        Text(
          '${displayDigits(progress.clamp(0, g.target))} من ${displayDigits(g.target)}',
          key: const Key('goal_progress'),
          style: const TextStyle(
              color: AppColors.cream,
              fontSize: 20,
              fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        done
            ? const PopIn(key: Key('goal_won'), child: _Won())
            : Text(
                switch (g.kind) {
                  GoalKind.lessons => 'يزيد العدد تلقائيًا كلما أكملت درسًا.',
                  GoalKind.days => 'يزيد العدد تلقائيًا في كل يوم تتعلّم فيه.',
                  GoalKind.custom => 'سجّل إنجازك كل يوم تعمل فيه بهدفك.',
                },
                key: const Key('goal_hint'),
                style: TextStyle(
                    color: AppColors.cream.withValues(alpha: 0.8),
                    fontSize: 16,
                    height: 1.5),
              ),
        if (g.kind == GoalKind.custom) ...[
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const Key('goal_check_in'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.navy,
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: g.checkedOn(today)
                ? null
                : () async {
                    Sfx.play(progress + 1 == g.target
                        ? SfxSound.cheer
                        : SfxSound.correct);
                    await _save(g.checkIn(today));
                  },
            icon: Icon(g.checkedOn(today) ? Icons.check_circle : Icons.add),
            label: Text(
                g.checkedOn(today) ? 'سجّلت إنجاز اليوم' : 'أنجزت اليوم',
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ),
        ],
        const SizedBox(height: 26),
        OutlinedButton(
          key: const Key('goal_change'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.cream,
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.6)),
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: () => setState(() {
            _editing = true;
            _kind = g.kind;
            _target = g.target;
            _text.text = g.text ?? '';
          }),
          child: const Text('غيّر الهدف', style: TextStyle(fontSize: 17)),
        ),
      ],
    );
  }

  Widget _picker() {
    final targets = goalTargets[_kind]!;
    if (!targets.contains(_target)) _target = targets[1];
    return ListView(
      padding: const EdgeInsets.all(20).clearOfSystemBar(context),
      children: [
        const Text('ما هدفك هذا الشهر؟',
            style: TextStyle(
                color: AppColors.cream,
                fontSize: 24,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
            'اختر هدفًا تقدر عليه. الهدف الصغير الذي تحققه أفضل من الكبير الذي تتركه.',
            style: TextStyle(
                color: AppColors.cream.withValues(alpha: 0.75),
                fontSize: 15,
                height: 1.5)),
        const SizedBox(height: 16),
        for (final (k, label, emoji) in const [
          (GoalKind.lessons, 'عدد دروس أكملها', '📚'),
          (GoalKind.days, 'عدد أيام أتعلّم فيها', '📅'),
          (GoalKind.custom, 'هدف أكتبه بنفسي', '✍️'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tactile(
              tapKey: Key('goal_kind_${k.name}'),
              color: _kind == k ? AppColors.gold : AppColors.cream,
              gradient: false,
              padding: const EdgeInsets.all(14),
              onTap: () => setState(() => _kind = k),
              child: Row(children: [
                EmojiOrText(emoji, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ),
                if (_kind == k)
                  const Icon(Icons.check_circle, color: AppColors.navy),
              ]),
            ),
          ),
        if (_kind == GoalKind.custom) ...[
          const SizedBox(height: 6),
          TextField(
            key: const Key('goal_text'),
            controller: _text,
            maxLength: 80,
            style: const TextStyle(color: AppColors.navy, fontSize: 18),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.cream,
              hintText: 'مثلًا: أصلّي السنن الرواتب',
              hintMaxLines: 3,
              counterStyle: const TextStyle(color: AppColors.cream),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 10),
        Text(_kind == GoalKind.lessons ? 'كم درسًا؟' : 'كم يومًا؟',
            style: const TextStyle(
                color: AppColors.gold,
                fontSize: 18,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ChipWrap(
          spacing: 10,
          children: [
            for (final t in targets)
              ChoiceChip(
                key: Key('goal_target_$t'),
                label: Text(displayDigits(t),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                selected: _target == t,
                onSelected: (_) => setState(() => _target = t),
              ),
          ],
        ),
        const SizedBox(height: 22),
        FilledButton(
          key: const Key('goal_save'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: AppColors.navy,
            minimumSize: const Size.fromHeight(56),
          ),
          onPressed: _kind == GoalKind.custom && _text.text.trim().isEmpty
              ? null
              : _create,
          child: const Text('ابدأ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

/// هدف الشهر تحقّق.
class _Won extends StatelessWidget {
  const _Won();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Row(
          children: [
            Icon3D('trophy', size: 64),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('حقّقت هدفك!',
                      style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 23,
                          fontWeight: FontWeight.w800)),
                  Text('ما شاء الله، بارك الله في جهدك',
                      style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 16,
                          height: 1.5,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// «دفتر تدبّر»: خواطر المراهق بعد السور. خاص به ومحفوظ على جهازه فقط.
class TadabburScreen extends ConsumerWidget {
  const TadabburScreen({super.key});

  Future<void> _write(ProviderContainer app, TadabburNotebook nb) async {
    final id = app.read(selectedChildIdProvider);
    if (id == null) return;
    await app
        .read(settingsRepositoryProvider)
        .write(tadabburKey(id), nb.encode());
    app.invalidate(tadabburProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nb = ref.watch(tadabburProvider);
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _ink,
        foregroundColor: Colors.white,
        title: const Text('دفتر تدبّر'),
      ),
      floatingActionButton: nb.hasError
          ? null
          : FloatingActionButton.extended(
              key: const Key('tadabbur_add'),
              backgroundColor: _ink,
              foregroundColor: Colors.white,
              onPressed: () {
                final app = ref.app;
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => _NewEntrySheet(
                      save: (e) async => _write(app,
                          (await app.read(tadabburProvider.future)).add(e))),
                );
              },
              icon: const Icon(Icons.edit),
              label: const Text('خاطرة جديدة', style: TextStyle(fontSize: 17)),
            ),
      body: nb.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(),
        data: (n) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 100)
              .clearOfSystemBar(context),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _ink.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(children: [
                Icon(Icons.lock_outline, color: _ink),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                      'دفترك خاص بك: محفوظ على جهازك فقط، ولا يظهر في تقرير الوالدين.',
                      key: Key('tadabbur_private'),
                      style: TextStyle(color: _ink, fontSize: 15, height: 1.5)),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            if (n.entries.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text(
                    'بعد أن تحفظ سورة أو تقرأ معانيها، اكتب هنا ما فهمته وما ستعمل به.',
                    key: Key('tadabbur_empty'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.navy, fontSize: 18, height: 1.6)),
              ),
            for (final (i, e) in n.entries.indexed)
              Card(
                key: Key('tadabbur_entry_$i'),
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                              '${e.surahTitle} • ${displayDigits(e.date.day)}/${displayDigits(e.date.month)}',
                              style: const TextStyle(
                                  color: _ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800)),
                        ),
                        IconButton(
                          key: Key('tadabbur_delete_$i'),
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline),
                          color: AppColors.navy.withValues(alpha: 0.5),
                          onPressed: () async {
                            final app = ref.app;
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text('حذف الخاطرة؟'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: const Text('إلغاء')),
                                  TextButton(
                                      key: const Key('tadabbur_delete_ok'),
                                      onPressed: () => Navigator.pop(c, true),
                                      child: const Text('حذف')),
                                ],
                              ),
                            );
                            if (ok == true) await _write(app, n.removeAt(i));
                          },
                        ),
                      ]),
                      for (final (q, a) in [
                        (tadabburQuestions[0], e.understood),
                        (tadabburQuestions[1], e.act),
                      ])
                        if (a.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(q,
                              style: TextStyle(
                                  color: AppColors.navy.withValues(alpha: 0.72),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700)),
                          Text(a,
                              style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 17,
                                  height: 1.5)),
                        ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NewEntrySheet extends ConsumerStatefulWidget {
  const _NewEntrySheet({required this.save});

  final Future<void> Function(TadabburEntry) save;

  @override
  ConsumerState<_NewEntrySheet> createState() => _NewEntrySheetState();
}

class _NewEntrySheetState extends ConsumerState<_NewEntrySheet> {
  ({int surah, String title})? _surah;
  final _understood = TextEditingController();
  final _act = TextEditingController();

  @override
  void dispose() {
    _understood.dispose();
    _act.dispose();
    super.dispose();
  }

  bool _saving = false;

  /// كم مرة أراد أن يحفظ قبل أن يختار السورة.
  int _asked = 0;

  bool get _ready =>
      !_saving &&
      (_understood.text.trim().isNotEmpty || _act.text.trim().isNotEmpty);

  /// تُغلق النافذة بعد الحفظ، فما لم يُحفظ يبقى أمامه كما كتبه.
  Future<void> _save() async {
    if (_surah == null) return setState(() => _asked++);
    setState(() => _saving = true);
    try {
      await widget.save(TadabburEntry(
        surah: _surah!.surah,
        surahTitle: _surah!.title,
        date: goalNow(),
        understood: _understood.text,
        act: _act.text,
      ));
      if (mounted) Navigator.pop(context);
    } on DatabaseException {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final band = ref.watch(selectedChildProvider).valueOrNull?.band() ??
        AgeBand.murahiqun;
    final surahs = ref.watch(reciteSurahsProvider(band)).valueOrNull ??
        const <({int surah, String title})>[];
    InputDecoration deco(String hint) => InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(
              18, 18, 18, 18 + MediaQuery.viewInsetsOf(context).bottom)
          .clearOfSystemBar(context),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('خاطرة جديدة',
                style: TextStyle(
                    color: _ink, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            SaidUnder(
              field: PickList(
                key: const Key('tadabbur_surah'),
                value: _surah?.surah,
                decoration: deco('اختر السورة'),
                names: {for (final s in surahs) s.surah: s.title},
                onChanged: (v) => setState(
                    () => _surah = surahs.firstWhere((s) => s.surah == v)),
              ),
              said: _asked > 0 && _surah == null ? 'اختر السورة أولًا' : null,
              asked: _asked,
            ),
            const SizedBox(height: 12),
            Text(tadabburQuestions[0],
                style: const TextStyle(
                    color: _ink, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              key: const Key('tadabbur_understood'),
              controller: _understood,
              minLines: 2,
              maxLines: 5,
              maxLength: TadabburNotebook.maxChars,
              decoration: deco('اكتب بأسلوبك...'),
              onChanged: (_) => setState(() {}),
            ),
            Text(tadabburQuestions[1],
                style: const TextStyle(
                    color: _ink, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              key: const Key('tadabbur_act'),
              controller: _act,
              minLines: 2,
              maxLines: 5,
              maxLength: TadabburNotebook.maxChars,
              decoration: deco('خطوة صغيرة تقدر عليها...'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            FilledButton(
              key: const Key('tadabbur_save'),
              style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  minimumSize: const Size.fromHeight(54)),
              onPressed: _ready ? _save : null,
              child: const Text('احفظ',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
