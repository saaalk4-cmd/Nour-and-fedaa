import 'dart:async';

import 'package:flutter/material.dart';

/// أول ما يُرى من فتح التطبيق. لا يُرسم شيء حتى تكتمل أول صفحة بصورها، فتبقى علامة
/// براق التي يعرضها أندرويد من أول لمسة (tool/ci/res)، ثم تأتي الصفحة كاملة. وما
/// يُفتح بعدها لا أثر له فيه.
class FirstSight extends StatefulWidget {
  const FirstSight({super.key, required this.child});

  final Widget child;

  /// من انتظر أكثر من هذا رأى ما عند التطبيق ولو لم يكتمل.
  static const patience = Duration(seconds: 2);

  @override
  State<FirstSight> createState() => _FirstSightState();
}

class _FirstSightState extends State<FirstSight> {
  late final Timer _patience;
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
    if (!_seen) WidgetsBinding.instance.allowFirstFrame();
    super.dispose();
  }

  void _look(Duration _) {
    if (!mounted || _seen) return;
    if (!_isWhole) {
      return WidgetsBinding.instance.addPostFrameCallback(_look);
    }
    _patience.cancel();
    _show();
  }

  void _show() {
    setState(() => _seen = true);
    WidgetsBinding.instance.allowFirstFrame();
  }

  /// ليس في الصفحة شيء لم يكتمل، ولا صورة ما زالت في الطريق.
  bool get _isWhole {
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

    context.visitChildElements(look);
    return whole;
  }

  // من لمس العلامة لا يفتح ما وراءها.
  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: !_seen, child: widget.child);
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
