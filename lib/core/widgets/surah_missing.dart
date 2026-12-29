import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import 'lantern_note.dart';

/// بدل سورة لم يصل نصها: يأتي من الإنترنت أول مرة، ثم يُحفظ على الهاتف. يقول للطفل ما
/// حدث، وتصل السورة وحدها حين يعود الإنترنت، أو بلمسة لمن لا يصبر.
class SurahMissing extends ConsumerStatefulWidget {
  const SurahMissing(
    this.surah, {
    super.key,
    this.what = 'السورة',
    this.textFree = false,
    this.inCard = false,
  });

  final int surah;

  /// ما ينتظره الطفل منها: «السورة» أو «الآية» أو «الآيات».
  final String what;

  /// للبراعم: صورة وزر بلا كلام.
  final bool textFree;

  /// في بطاقة آية: بلا فانوس، والصفحة لما حولها.
  final bool inCard;

  @override
  ConsumerState<SurahMissing> createState() => _SurahMissingState();
}

class _SurahMissingState extends ConsumerState<SurahMissing> {
  /// كم ثانية ينتظر بعد كل فشل ليحاول وحده: يطول، فلا يُثقل على مصدر السور.
  static const _waits = [5, 10, 20, 40, 60];
  int _failed = 0;
  Timer? _next;

  late final AppLifecycleListener _phone;

  @override
  void initState() {
    super.initState();
    ref.listenManual(surahProvider(widget.surah), (_, s) {
      if (s.isLoading || !s.hasError) return;
      _next?.cancel();
      _next = Timer(
          Duration(seconds: _waits[min(_failed++, _waits.length - 1)]), _again);
    }, fireImmediately: true);
    // من خرج ليفتح الإنترنت وعاد لا ينتظر.
    _phone = AppLifecycleListener(
        onHide: () => _next?.cancel(),
        onResume: () {
          _failed = 0;
          _again();
        });
  }

  @override
  void dispose() {
    _next?.cancel();
    _phone.dispose();
    super.dispose();
  }

  /// يُسأل عنها من جديد، إلا والجواب في الطريق.
  void _again() {
    _next?.cancel();
    if (ref.read(surahProvider(widget.surah)).isLoading) return;
    ref.invalidate(surahProvider(widget.surah));
  }

  @override
  Widget build(BuildContext context) {
    final title = 'لم تصل ${widget.what} بعد';
    const line = 'تحتاج إلى الإنترنت أول مرة فقط.';
    final button = AgainButton(
      tapKey: const Key('surah_retry'),
      trying: ref.watch(surahProvider(widget.surah)).isLoading,
      textFree: widget.textFree,
      onTap: () {
        _failed = 0;
        _again();
      },
    );
    if (!widget.inCard) {
      return LanternNote(title,
          line: line,
          sign: Icons.wifi_off_rounded,
          textFree: widget.textFree,
          button: button);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NoteRow(title, line: line, sign: Icons.wifi_off_rounded),
        const SizedBox(height: 12),
        button,
      ],
    );
  }
}
