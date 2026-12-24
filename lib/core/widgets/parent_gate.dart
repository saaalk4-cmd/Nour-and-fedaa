import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/providers.dart';
import 'pin_entry.dart';

/// بوابة ولي الأمر قبل أي رابط خارجي (شرط سياسة Google Play للأسر)، وقبل كل ما
/// يقرّره ولي الأمر من شاشة الطفل. [reason]: لماذا نطلب الرمز.
Future<bool> askParentPin(
  BuildContext context,
  WidgetRef ref, {
  String reason = 'أدخل رمز ولي الأمر لفتح المصدر خارج التطبيق',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => _GateDialog(ref: ref, reason: reason),
  );
  return ok == true;
}

/// يفتح رابط مصدر بعد رمز ولي الأمر.
Future<void> openExternalForParent(
    BuildContext context, WidgetRef ref, String url) async {
  if (!await askParentPin(context, ref)) return;
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } on PlatformException {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('لا يوجد على هذا الهاتف متصفح يفتح المصدر.')));
  }
}

class _GateDialog extends StatefulWidget {
  const _GateDialog({required this.ref, required this.reason});
  final WidgetRef ref;
  final String reason;

  @override
  State<_GateDialog> createState() => _GateDialogState();
}

class _GateDialogState extends State<_GateDialog> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('لولي الأمر', textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.reason, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            PinEntry(
              error: _error,
              onCompleted: (pin) async {
                final ok = await widget.ref
                    .read(settingsRepositoryProvider)
                    .verifyPin(pin);
                if (!context.mounted) return;
                if (ok) {
                  Navigator.pop(context, true);
                } else {
                  setState(() => _error = 'الرمز غير صحيح');
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء')),
      ],
    );
  }
}
