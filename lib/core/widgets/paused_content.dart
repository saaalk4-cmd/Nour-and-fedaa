import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../theme/app_theme.dart';
import 'celebration.dart';
import 'lantern_note.dart';

/// بدل درس أو قصة أوقفها فريق براق مؤقتًا للمراجعة: رسالة هادئة وزر رجوع.
class PausedContentScreen extends ConsumerWidget {
  const PausedContentScreen.lesson({super.key})
      : _title = 'نراجع هذا الدرس الآن',
        _line = 'يرجع قريبًا إن شاء الله.';

  const PausedContentScreen.story({super.key})
      : _title = 'نراجع هذه القصة الآن',
        _line = 'ترجع قريبًا إن شاء الله.';

  final String _title, _line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textFree =
        ref.watch(selectedChildProvider).valueOrNull?.band() == AgeBand.buraem;
    return Scaffold(
      key: const Key('content_paused'),
      backgroundColor: AppColors.cream,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent),
      body: LanternNote(
        _title,
        line: _line,
        pose: MascotPose.explain,
        sign: Icons.hourglass_bottom_rounded,
        textFree: textFree,
        button: NoteButton(Icons.arrow_back_rounded, 'رجوع',
            tapKey: const Key('note_back'),
            textFree: textFree,
            onTap: () => Navigator.of(context).maybePop()),
      ),
    );
  }
}
