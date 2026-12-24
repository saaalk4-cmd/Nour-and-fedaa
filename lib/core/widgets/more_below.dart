import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';
import 'tactile.dart';

/// يمرّر الصفحة أقل ما يلزم ليظهر [target] كله بعد أن تتغير المقاسات حوله (لوحة
/// رد طلعت من تحت، أو خانة امتلأت فوقه). والأطول من الشاشة يبقى جزء منه يملؤها.
void keepOnScreen(BuildContext target) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!target.mounted) return;
    final p = Scrollable.maybeOf(target)?.position;
    final box = target.findRenderObject();
    final page = RenderAbstractViewport.maybeOf(box);
    if (p == null || box == null || page == null) return;
    final top = page.getOffsetToReveal(box, 0).offset;
    final end = page.getOffsetToReveal(box, 1).offset;
    final near = min(max(p.pixels, min(top, end)), max(top, end));
    final to = min(max(near, p.minScrollExtent), p.maxScrollExtent);
    if ((to - p.pixels).abs() < 1) return;
    p.animateTo(to,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  });
}

/// يلفّ صفحة تُمرَّر: ما دام تحتها كلام أو اختيارات لم تظهر بعد يطفو سهم لأسفل
/// فوق آخرها، ولمسه ينزل بالصفحة. ويختفي وحده عند الوصول إلى آخرها.
class MoreBelow extends StatefulWidget {
  const MoreBelow({super.key, required this.child, this.show = true});

  /// الصفحة القابلة للتمرير نفسها (SingleChildScrollView أو ListView…).
  final Widget child;

  /// يُطفأ حين لا يبقى للطفل ما يفعله تحت (حلّ السؤال أو أنهى اللعبة).
  final bool show;

  /// ما دون هذا فراغ في آخر الصفحة لا يستحق سهمًا.
  static const slack = 20.0;

  @override
  State<MoreBelow> createState() => _MoreBelowState();
}

class _MoreBelowState extends State<MoreBelow> {
  bool _more = false;
  BuildContext? _page;

  bool _see(ScrollMetrics m, int depth, BuildContext? page) {
    if (depth != 0 || m.axis != Axis.vertical) return false;
    _page = page ?? _page;
    final more = m.extentAfter > MoreBelow.slack;
    if (more == _more) return false;
    void set() {
      if (mounted && more != _more) setState(() => _more = more);
    }

    // قد يصل الإشعار أثناء التخطيط نفسه، وحينها لا يصح إعادة البناء فورًا.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => set());
    } else {
      set();
    }
    return false;
  }

  void _down() {
    final page = _page;
    if (page == null || !page.mounted) return;
    final p = Scrollable.maybeOf(page)?.position;
    if (p == null) return;
    p.animateTo(
        (p.pixels + p.viewportDimension * 0.75).clamp(0, p.maxScrollExtent),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _see(n.metrics, n.depth, n.context),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) => _see(n.metrics, n.depth, n.context),
              child: widget.child,
            ),
          ),
          if (_more && widget.show)
            // على الحافة لا في الوسط، فلا يغطي كلمة من آية أو حديث.
            PositionedDirectional(
              end: 2,
              bottom: 6,
              // قارئ الشاشة يمرّر وحده، فلا يحتاج هذا الزر.
              child: ExcludeSemantics(
                child: Breathing(
                  amount: 0.14,
                  child: GestureDetector(
                    key: const Key('more_below'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _down,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.navy.withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 3)),
                        ],
                      ),
                      child: const Icon(Icons.keyboard_arrow_down_rounded,
                          color: AppColors.navy, size: 30),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}
