import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'celebration.dart';

/// اليوم ووقته (صباح، ظهر، مساء، ليل).
typedef DayMoment = ({DateTime day, DayPart part});

DayMoment _now() {
  final t = DayPart.clock();
  return (day: DateTime(t.year, t.month, t.day), part: DayPart.of(t));
}

/// اليوم ووقته كما تعرضهما الشاشات الآن. يجدّده [DayWatch].
final momentProvider = StateProvider<DayMoment>((_) => _now());

/// اليوم وحده: تراقبه شاشة تعرض ما يخصّ اليوم.
final todayProvider =
    Provider<DateTime>((ref) => ref.watch(momentProvider).day);

extension EachDay on Ref {
  /// لما يُحسب لليوم: يُعاد حسابه مع كل يوم جديد، ويبقى ما قبله حتى يصل.
  void eachDay() => listen(todayProvider, (_, __) => invalidateSelf());
}

/// يبقى التطبيق في ذاكرة الهاتف أيامًا، فمن تركه ليلًا وعاد إليه صباحًا لم يفتحه
/// من جديد، ووجد صلوات أمس ومراجعته وتحية الليل. فننظر إلى الساعة كلما عاد، وكل
/// دقيقة وهو مفتوح.
class DayWatch extends ConsumerStatefulWidget {
  const DayWatch({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DayWatch> createState() => _DayWatchState();
}

class _DayWatchState extends ConsumerState<DayWatch>
    with WidgetsBindingObserver {
  late final Timer _minutes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minutes = Timer.periodic(const Duration(minutes: 1), (_) => _look());
  }

  @override
  void dispose() {
    _minutes.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _look();

  void _look() {
    final shown = ref.read(momentProvider.notifier), now = _now();
    if (shown.state != now) shown.state = now;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
