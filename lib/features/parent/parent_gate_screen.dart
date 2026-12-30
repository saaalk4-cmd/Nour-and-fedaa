import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/parent_gate.dart';
import '../../data/providers.dart';

/// بوابة لوحة ولي الأمر: التحقق من الرمز (يُنشأ أثناء التسجيل).
class ParentGateScreen extends ConsumerWidget {
  const ParentGateScreen({super.key, this.again = false});

  /// تُرك الهاتف وصفحات الأهل مفتوحة تحت هذه: الرمز يعيد ولي الأمر إليها كما
  /// تركها، والرجوع إلى رئيسية الطفل.
  final bool again;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: !again,
      onPopInvokedWithResult: (left, _) {
        if (!left) context.go('/home');
      },
      child: Scaffold(
        backgroundColor: AppColors.cream,
        appBar: AppBar(title: const Text('لوحة ولي الأمر')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'أدخل رمز ولي الأمر',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                ParentPin(
                  onRight: () => again
                      ? context.pop()
                      : context.pushReplacement('/parent/dashboard'),
                ),
                // الحساب المحلي لا يؤكده أحد.
                if (ref.watch(accountProvider).valueOrNull?.isLocal == false)
                  TextButton(
                    key: const Key('forgot_pin'),
                    onPressed: () => context.push('/forgot-pin'),
                    child: const Text('نسيت الرمز؟'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
