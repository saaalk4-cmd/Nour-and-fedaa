import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/parent_gate.dart';
import '../../core/widgets/pin_entry.dart';
import '../../core/widgets/said.dart';
import '../../data/providers.dart';

enum _Step { current, fresh, confirm }

/// تغيير رمز ولي الأمر: الحالي ← الجديد ← تأكيد الجديد.
class ChangePinScreen extends ConsumerStatefulWidget {
  const ChangePinScreen({super.key, this.confirmed = false});

  /// نسي الحالي وأكّد حسابه، فيبدأ بالجديد.
  final bool confirmed;

  @override
  ConsumerState<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends ConsumerState<ChangePinScreen> {
  late _Step _step = widget.confirmed ? _Step.fresh : _Step.current;
  String? _fresh;
  String? _error;

  Future<void> _onPin(String pin) async {
    if (_step == _Step.fresh) {
      setState(() {
        _fresh = pin;
        _step = _Step.confirm;
        _error = null;
      });
      return;
    }
    if (pin != _fresh) {
      setState(() {
        _fresh = null;
        _step = _Step.fresh;
        _error = 'الرمزان غير متطابقين، حاول من جديد';
      });
      return;
    }
    await ref.read(settingsRepositoryProvider).setPin(pin);
    if (!mounted) return;
    say(ScaffoldMessenger.of(context), 'تم تغيير الرمز', done: true);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      _Step.current => 'أدخل الرمز الحالي',
      _Step.fresh => 'اختر رمزًا جديدًا',
      _Step.confirm => 'أعد إدخال الرمز الجديد',
    };
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(title: const Text('تغيير الرمز السري')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 24,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 20),
              if (_step == _Step.current)
                ParentPin(
                  wrong: 'الرمز الحالي غير صحيح',
                  onRight: () => setState(() => _step = _Step.fresh),
                )
              else
                PinEntry(onCompleted: _onPin, error: _error),
            ],
          ),
        ),
      ),
    );
  }
}
