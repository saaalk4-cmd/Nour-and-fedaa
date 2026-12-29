import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import 'day_watch.dart';

/// يعدّ وقت استخدام الطفل المختار (والتطبيق في الواجهة) ويحفظه كل [tick].
class UsageTracker extends ConsumerStatefulWidget {
  const UsageTracker({
    super.key,
    required this.child,
    this.tick = const Duration(seconds: 15),
    this.secondsPerTick,
  });

  final Widget child;
  final Duration tick;

  /// الثواني المضافة في كل نبضة (الافتراضي: مدة النبضة، وللاختبار فقط يمكن تغييره).
  final int? secondsPerTick;

  @override
  ConsumerState<UsageTracker> createState() => _UsageTrackerState();
}

class _UsageTrackerState extends ConsumerState<UsageTracker>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _resumed = true;

  /// الطفل واليوم اللذان قُرئ وقتهما.
  (int?, DateTime)? _loadedFor;

  /// من وقته ما لم يجد مكانًا على الهاتف بعد: يُحسب من يومه، ويُحفظ حين يجده.
  int _unsaved = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(widget.tick, (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
  }

  Future<void> _onTick() async {
    final id = ref.read(selectedChildIdProvider);
    if (id == null || !_resumed || ref.read(usagePauseProvider).active) return;
    final repo = ref.read(usageRepositoryProvider);
    final secs = _unsaved + (widget.secondsPerTick ?? widget.tick.inSeconds);
    _unsaved = 0;
    try {
      await AppDatabase.quietly(() => repo.add(id, secs));
    } on DatabaseException {
      _unsaved = secs;
    }
    final today = await repo.secondsOn(id, DateTime.now()) + _unsaved;
    if (mounted) ref.read(todaySecondsProvider.notifier).state = today;
  }

  Future<void> _loadFor(int? id, DateTime day) async {
    final which = (id, day);
    if (which == _loadedFor) return;
    _loadedFor = which;
    _unsaved = 0;
    if (id == null) {
      ref.read(todaySecondsProvider.notifier).state = 0;
      return;
    }
    final today =
        await ref.read(usageRepositoryProvider).secondsOn(id, DateTime.now());
    if (mounted && _loadedFor == which) {
      ref.read(todaySecondsProvider.notifier).state = today;
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = ref.watch(selectedChildIdProvider);
    final day = ref.watch(todayProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFor(id, day));
    return widget.child;
  }
}
