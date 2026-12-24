import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// حلقة تدور حول زر التلاوة حين يتأخر صوتها (إنترنت بطيء)، فيعرف الطفل أنها
/// قادمة ولا يكرّر الضغط. لا تظهر إن جاء الصوت سريعًا كعادته.
class SoundRing extends StatefulWidget {
  const SoundRing({
    super.key,
    required this.waiting,
    required this.child,
    this.color = AppColors.navy,
    this.stroke = 5,
  });

  /// بدأ التشغيل ولم يُسمع الصوت بعد.
  final bool waiting;
  final Widget child;
  final Color color;
  final double stroke;

  static const delay = Duration(milliseconds: 500);

  @override
  State<SoundRing> createState() => _SoundRingState();
}

class _SoundRingState extends State<SoundRing> {
  Timer? _late;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    if (widget.waiting) _wait();
  }

  @override
  void didUpdateWidget(SoundRing old) {
    super.didUpdateWidget(old);
    if (widget.waiting == old.waiting) return;
    _late?.cancel();
    _show = false;
    if (widget.waiting) _wait();
  }

  void _wait() => _late = Timer(SoundRing.delay, () {
        if (mounted) setState(() => _show = true);
      });

  @override
  void dispose() {
    _late?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (_show)
            Positioned(
              left: -widget.stroke,
              top: -widget.stroke,
              right: -widget.stroke,
              bottom: -widget.stroke,
              child: IgnorePointer(
                child: CircularProgressIndicator(
                  key: const Key('sound_ring'),
                  strokeWidth: widget.stroke,
                  strokeCap: StrokeCap.round,
                  color: widget.color,
                  semanticsLabel: 'يجري تحميل التلاوة',
                ),
              ),
            ),
        ],
      );
}
