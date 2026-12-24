import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../feedback/one_voice.dart';

/// الهاتف يطفئ شاشته بعد نصف دقيقة بلا لمس، والطفل يسمع ويردّد ويقرأ أطول من
/// ذلك. فتبقى مضاءة ما دام صوت جاريًا، و[rest] بعد آخر صوت أو لمسة، ثم يعود
/// الأمر إلى الهاتف، فلا تفرغ بطارية هاتف تُرك مفتوحًا.
///
/// ومن غادر التطبيق وقف صوته حتى يعود ([OneVoice]). إلا «ركن الاستماع»
/// ([OneVoice.overnight]): يكمل، والشاشة للهاتف يطفئها كعادته.
class StayAwake extends StatefulWidget {
  const StayAwake(
      {super.key, required this.child, this.rest = const Duration(minutes: 2)});

  final Widget child;
  final Duration rest;

  /// للهاتف: أبقِ الشاشة مضاءة، أو كما تشاء. يُستبدل في الاختبارات.
  static Future<void> Function(bool on) lamp =
      (on) => WakelockPlus.toggle(enable: on);

  @override
  State<StayAwake> createState() => _StayAwakeState();
}

class _StayAwakeState extends State<StayAwake> with WidgetsBindingObserver {
  Timer? _rest;
  bool _lit = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    OneVoice.busy.addListener(_moved);
    OneVoice.overnight.addListener(_moved);
    _moved();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OneVoice.busy.removeListener(_moved);
    OneVoice.overnight.removeListener(_moved);
    _rest?.cancel();
    _light(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        OneVoice.show();
        _moved();
      case AppLifecycleState.inactive:
        break; // نافذة فوق التطبيق، وهو ما زال يُرى
      case AppLifecycleState.hidden ||
            AppLifecycleState.paused ||
            AppLifecycleState.detached:
        OneVoice.hide();
    }
  }

  /// لمسة، أو صوت بدأ أو انتهى: يبدأ العدّ من جديد.
  void _moved() {
    _rest?.cancel();
    if (OneVoice.overnight.value) return _light(false);
    _rest = Timer(widget.rest, () => _light(OneVoice.busy.value));
    _light(true);
  }

  void _light(bool on) {
    if (on == _lit) return;
    _lit = on;
    unawaited(StayAwake.lamp(on)
        .catchError((Object e) => debugPrint('stay awake failed: $e')));
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _moved(),
        child: widget.child,
      );
}
