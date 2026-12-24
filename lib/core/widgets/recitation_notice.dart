import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/age_band.dart';

/// يقول للطفل لماذا سكت القارئ، في أي شاشة كان. وللبراعم صورة بلا كلام، ويقرؤها
/// قارئ الشاشة.
class RecitationNotice extends ConsumerWidget {
  const RecitationNotice({super.key, required this.child});

  final Widget child;

  static const _why = 'تعذّر تشغيل التلاوة، تأكد من الاتصال بالإنترنت';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(recitationFailedProvider, (_, __) {
      final kid = ref.read(selectedChildProvider).valueOrNull;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: kid?.band() == AgeBand.buraem
              ? const Icon(Icons.wifi_off_rounded,
                  color: Colors.white, size: 40, semanticLabel: _why)
              : const Row(children: [
                  Icon(Icons.wifi_off_rounded, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(child: Text(_why)),
                ]),
        ));
    });
    return child;
  }
}
