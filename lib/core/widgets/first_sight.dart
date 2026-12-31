import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// أول ما يُرى من فتح التطبيق. لا يُرسم شيء حتى تكتمل أول صفحة بصورها، فتبقى علامة
/// براق التي يعرضها أندرويد من أول لمسة (tool/ci/res)، ثم تأتي الصفحة كاملة. وما
/// يُفتح بعدها لا أثر له فيه.
///
/// وقبل الصفحة رسمة واحدة: [mark] وحدها في مكانها. أندرويد يرفع علامته مع أول رسمة
/// للتطبيق، والهاتف الضعيف يأخذ في رسم أول صفحة وقتًا يُرى، فلا تفرغ فيه الشاشة.
class FirstSight extends StatefulWidget {
  const FirstSight({super.key, required this.mark, required this.child});

  final Widget mark;
  final Widget child;

  /// من انتظر أكثر من هذا رأى ما عند التطبيق ولو لم يكتمل.
  static const patience = Duration(seconds: 2);

  @override
  State<FirstSight> createState() => _FirstSightState();
}

class _FirstSightState extends State<FirstSight> {
  final _page = GlobalKey(), _mark = GlobalKey();
  late final Timer _patience;

  /// لم يُرسم شيء بعد.
  var _held = true;

  /// رُسمت العلامة، وجاء دور الصفحة.
  var _seen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
      ..deferFirstFrame()
      ..addPostFrameCallback(_look);
    _patience = Timer(FirstSight.patience, _show);
  }

  @override
  void dispose() {
    _patience.cancel();
    if (_held) WidgetsBinding.instance.allowFirstFrame();
    super.dispose();
  }

  void _look(Duration _) {
    if (!mounted || !_held) return;
    if (!_isWhole(_page)) {
      return WidgetsBinding.instance.addPostFrameCallback(_look);
    }
    _patience.cancel();
    _show();
  }

  void _show() {
    _held = false;
    WidgetsBinding.instance.allowFirstFrame();
    // العلامة لا يُنتظر لها: إن لم تصل صورتها فالصفحة مباشرة. وكذلك قبل أندرويد 10:
    // صفحاتنا هناك فوق أزرار الهاتف لا وراءها، فوسطها أعلى من علامته، فتقفز.
    if (!_isWhole(_mark) || View.of(context).viewPadding.bottom == 0) {
      return _open();
    }
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _open();
      })
      ..scheduleFrame();
  }

  void _open() => setState(() => _seen = true);

  /// ليس في [part] شيء لم يكتمل، ولا صورة ما زالت في الطريق.
  bool _isWhole(GlobalKey part) {
    var whole = true;
    void look(Element e) {
      whole = whole &&
          switch (e.widget) {
            Unfinished(:final done) => done,
            RawImage(:final image) => image != null,
            _ => true,
          };
      if (whole) e.visitChildren(look);
    }

    look(part.currentContext! as Element);
    return whole;
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          Visibility.maintain(key: _page, visible: _seen, child: widget.child),
          // ومن لمس العلامة لا يفتح ما وراءها.
          if (!_seen)
            Positioned.fill(
              key: _mark,
              child: ColoredBox(
                color: AppColors.cream,
                child: Center(child: widget.mark),
              ),
            ),
        ],
      );
}

/// [child] ليس صفحة كاملة ما لم تصل بياناتها ([done]): علامة، أو تحية تنتظر
/// بطاقاتها، أو حلقة تدور.
class Unfinished extends StatelessWidget {
  const Unfinished({super.key, this.done = false, required this.child});

  final bool done;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
