import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/db/app_database.dart';
import '../theme/app_theme.dart';
import 'lantern_note.dart';

/// يقول للطفل ولولي أمره إن ما فعلاه لم يُحفظ، في أي شاشة كانا وفوق أي نافذة: هاتف
/// امتلأت ذاكرته لا يحفظ شيئًا، ولا يعرف ذلك من ينظر إلى التطبيق.
class SaveNotice extends StatefulWidget {
  const SaveNotice({super.key, required this.child});

  final Widget child;

  static const title = 'لا يُحفظ شيء الآن';
  static const line =
      'قد تكون ذاكرة الهاتف ممتلئة، فليُفرغ ولي الأمر قليلًا منها.';
  static const sign = Icons.sd_card_alert_rounded;

  /// كم يبقى إن لم يُغلق بلمسة.
  static const stays = Duration(seconds: 6);

  /// وكم يمضي قبل أن يعود، ويتضاعف كل مرة: من يلوّن لوحة كاملة يعرف من أول مرة.
  static const rests = Duration(seconds: 15);

  @override
  State<SaveNotice> createState() => _SaveNoticeState();
}

class _SaveNoticeState extends State<SaveNotice> {
  final _notSaved = AppDatabase.instance.notSaved;
  Timer? _leaving, _resting;
  var _shown = false, _times = 0;

  @override
  void initState() {
    super.initState();
    _notSaved.addListener(_tell);
  }

  @override
  void dispose() {
    _notSaved.removeListener(_tell);
    _leaving?.cancel();
    _resting?.cancel();
    super.dispose();
  }

  void _tell() {
    if (_resting?.isActive ?? false) return;
    _resting = Timer(SaveNotice.rests * (1 << min(_times++, 5)), () {});
    _leaving = Timer(SaveNotice.stays, _leave);
    setState(() => _shown = true);
  }

  void _leave() {
    _leaving?.cancel();
    setState(() => _shown = false);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: SafeArea(
            bottom: false,
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: still ? 0 : 300),
              transitionBuilder: (card, a) => SlideTransition(
                position: Tween(begin: const Offset(0, -1), end: Offset.zero)
                    .animate(
                        CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
                child: FadeTransition(opacity: a, child: card),
              ),
              child: _shown ? _card() : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _card() => Padding(
        padding: const EdgeInsets.all(10),
        child: Material(
          key: const Key('save_notice'),
          color: Colors.white,
          elevation: 8,
          shadowColor: AppColors.navy,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: AppColors.gold, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: _leave,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Semantics(
                liveRegion: true,
                child: const NoteRow(SaveNotice.title,
                    line: SaveNotice.line, sign: SaveNotice.sign),
              ),
            ),
          ),
        ),
      );
}
