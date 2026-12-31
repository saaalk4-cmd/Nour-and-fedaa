import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'first_sight.dart';

/// يظهر [child] حين تصل [data] كلها، مرة واحدة وكل شيء في مكانه. بطاقة تصل
/// بياناتها متأخرة تدفع ما تحتها، والطفل يهمّ بلمسه.
class WhenReady extends ConsumerStatefulWidget {
  const WhenReady({
    super.key,
    required this.data,
    this.patience = usual,
    this.waiting = const Center(child: CircularProgressIndicator()),
    required this.child,
  });

  final List<ProviderListenable<AsyncValue<Object?>>> data;

  /// ما تأخر أكثر من هذا لا ينتظره الباقي. و null لما لا معنى له بلا [data]،
  /// كسؤال على آية: ينتظرها حتى تصل أو يتعذّر تحميلها.
  final Duration? patience;
  static const usual = Duration(seconds: 3);

  /// ما يظهر حتى تصل. ولا يعود بعدها ولو تجدّد بعضها.
  final Widget waiting;
  final Widget child;

  @override
  ConsumerState<WhenReady> createState() => _WhenReadyState();
}

class _WhenReadyState extends ConsumerState<WhenReady> {
  var _ready = false;
  Timer? _patience;

  @override
  void initState() {
    super.initState();
    if (widget.patience case final patience?) {
      _patience = Timer(patience, () => setState(() => _ready = true));
    }
  }

  @override
  void dispose() {
    _patience?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // تُراقَب كلها دائمًا، فلا يُنسى بعضها قبل أن تُبنى بطاقته.
    final now = [for (final d in widget.data) ref.watch(d)];
    if (now.every((v) => v.hasValue || v.hasError)) {
      _ready = true;
      _patience?.cancel();
    }
    return Unfinished(
        done: _ready, child: _ready ? widget.child : widget.waiting);
  }
}
