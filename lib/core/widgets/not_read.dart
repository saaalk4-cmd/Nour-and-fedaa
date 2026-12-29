import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/age_band.dart';
import 'lantern_note.dart';
import 'save_notice.dart';

/// بدل صفحة لم يُقرأ ما فيها من الهاتف. تُقرأ من جديد بلمسة، أو وحدها حين يعود من خرج
/// ليُفرغ قليلًا من ذاكرته.
class NotRead extends ConsumerStatefulWidget {
  const NotRead(
      {super.key, this.night = false, this.forParents = false, this.onAgain});

  /// على صفحة داكنة.
  final bool night;

  /// صفحة لولي الأمر، ولو كان الطفل المختار من البراعم.
  final bool forParents;

  /// ما يُفعل مع القراءة من جديد.
  final VoidCallback? onAgain;

  @override
  ConsumerState<NotRead> createState() => _NotReadState();
}

class _NotReadState extends ConsumerState<NotRead> {
  late final AppLifecycleListener _phone;

  @override
  void initState() {
    super.initState();
    _phone = AppLifecycleListener(onResume: _again);
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _again() {
    ref.app.readAgain();
    widget.onAgain?.call();
  }

  @override
  Widget build(BuildContext context) {
    final textFree = !widget.forParents &&
        ref.watch(selectedChildProvider).valueOrNull?.band() == AgeBand.buraem;
    return LanternNote(
      'لم تُفتح هذه الصفحة',
      line: 'قد تكون ذاكرة الهاتف ممتلئة. يُفرغ ولي الأمر قليلًا منها، ثم '
          'حاول مرة أخرى.',
      sign: SaveNotice.sign,
      night: widget.night,
      textFree: textFree,
      button: AgainButton(
          tapKey: const Key('read_again'), textFree: textFree, onTap: _again),
    );
  }
}

/// بدل صفحة لم تُقرأ بعد: دائرة و[what] في الطريق، والخبر إن تعذّرت قراءته. فلا تُفتح
/// صفحة فارغة يُكتب ما فيها فوق ما صنعه الطفل من قبل.
class NotYet extends StatelessWidget {
  const NotYet(this.what,
      {super.key, this.night = false, this.forParents = false});

  final List<AsyncValue<Object?>> what;
  final bool night, forParents;

  @override
  Widget build(BuildContext context) => what.any((v) => v.hasError)
      ? NotRead(night: night, forParents: forParents)
      : const Center(child: CircularProgressIndicator());
}

extension Unread on AsyncValue<Object?> {
  /// لم تصل قراءته، أو تعذّرت ولو عُرف ما كان قبلها.
  bool get unread => isLoading || hasError;
}
