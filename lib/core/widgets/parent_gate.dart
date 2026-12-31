import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../theme/app_theme.dart';
import 'more_below.dart';
import 'pin_entry.dart';
import 'said.dart';

/// بوابة ولي الأمر قبل أي رابط خارجي (شرط سياسة Google Play للأسر)، وقبل كل ما
/// يقرّره ولي الأمر من شاشة الطفل. [reason]: لماذا نطلب الرمز.
Future<bool> askParentPin(
  BuildContext context,
  WidgetRef ref, {
  String reason = 'أدخل رمز ولي الأمر لفتح المصدر خارج التطبيق',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _GateDialog(reason),
  );
  return ok == true;
}

/// يفتح رابط مصدر بعد رمز ولي الأمر.
Future<void> openExternalForParent(
    BuildContext context, WidgetRef ref, String url) async {
  final app = ref.app;
  if (!await askParentPin(context, ref)) return;
  if (await isWithTheChild(app)) {
    if (context.mounted) {
      say(ScaffoldMessenger.of(context), takeItBackFirst);
    }
    return;
  }
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } on PlatformException {
    if (!context.mounted) return;
    say(ScaffoldMessenger.of(context),
        'لا يوجد على هذا الهاتف متصفح يفتح المصدر');
  }
}

/// يسأل عن رمز ولي الأمر، ويستدعي [onRight] إن كان هو. وبعد رموز خاطئة كثيرة
/// ([PinTries]) تنتظر الأرقام، ويقول كم بقي.
class ParentPin extends ConsumerStatefulWidget {
  const ParentPin(
      {super.key,
      required this.onRight,
      this.wrong = 'الرمز غير صحيح',
      this.onCancel});

  final VoidCallback onRight;

  /// ما يُقال لمن أخطأ.
  final String wrong;
  final VoidCallback? onCancel;

  @override
  ConsumerState<ParentPin> createState() => _ParentPinState();
}

class _ParentPinState extends ConsumerState<ParentPin> {
  String? _error;
  var _wait = Duration.zero;
  Timer? _again;

  @override
  void initState() {
    super.initState();
    _askWait();
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  Future<void> _askWait() async {
    var left = _wait;
    try {
      left = await ref.read(settingsRepositoryProvider).pinWait();
    } on DatabaseException {/* يبقى ما كان، ويُسأل ثانية مع الرمز */}
    if (!mounted) return;
    _again?.cancel();
    if (left > Duration.zero) {
      _again = Timer(const Duration(seconds: 1), _askWait);
      _error = null;
    }
    setState(() => _wait = left);
  }

  Future<void> _check(String pin) async {
    var why = widget.wrong;
    try {
      if (await ref.read(settingsRepositoryProvider).verifyPin(pin)) {
        return mounted ? widget.onRight() : null;
      }
    } on DatabaseException {
      why = 'تعذّرت قراءة الرمز، حاول مرة أخرى';
    }
    if (!mounted) return;
    setState(() => _error = why);
    await _askWait();
  }

  @override
  Widget build(BuildContext context) {
    final wait = _wait > Duration.zero;
    // الثانية التي لم تكتمل ثانية باقية.
    final seconds = (_wait.inMilliseconds / 1000).ceil();
    final left = '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';
    return PinEntry(
      onCompleted: wait ? null : _check,
      error: wait ? 'انتظر $left ثم حاول' : _error,
      onCancel: widget.onCancel,
    );
  }
}

class _GateDialog extends StatelessWidget {
  const _GateDialog(this.reason);
  final String reason;

  @override
  Widget build(BuildContext context) {
    const words = TextStyle(color: AppColors.navy, height: 1.35);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // لوحة الأرقام ظاهرة كلها دائمًا، وما لم يسعه المكان من الكلام يُمرَّر.
            Flexible(
              child: MoreBelow(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Text('لولي الأمر',
                          style: words.copyWith(
                              fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(reason,
                          textAlign: TextAlign.center,
                          style: words.copyWith(fontSize: 16)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            ParentPin(
              onRight: () => Navigator.pop(context, true),
              onCancel: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    );
  }
}
