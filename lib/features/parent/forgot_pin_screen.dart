import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/email_line.dart';
import '../../core/widgets/said.dart';
import '../../data/models/parent_account.dart';
import '../../data/providers.dart';
import '../../data/repositories/account_repository.dart';
import '../onboarding/onboarding_scaffold.dart';

/// من نسي رمز لوحته: يدخل بحسابه من جديد، ثم يختار رمزًا غيره.
class ForgotPinScreen extends ConsumerStatefulWidget {
  const ForgotPinScreen({super.key});

  @override
  ConsumerState<ForgotPinScreen> createState() => _ForgotPinScreenState();
}

class _ForgotPinScreenState extends ConsumerState<ForgotPinScreen> {
  final _password = TextEditingController();
  bool _busy = false;

  /// ما منعه، أو أن الرابط أُرسل.
  Said? _said;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  /// يطلب [what] من الحساب، ثم يقول [done]، أو ما منعه.
  Future<void> _ask(Future<void> Function(AccountRepository) what,
      {String? done}) async {
    setState(() {
      _busy = true;
      _said = null;
    });
    try {
      await what(ref.read(accountRepositoryProvider));
      if (done != null) _said = Said(done, done: true);
    } on AccountException catch (e) {
      _said = Said(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(ParentAccount? account) => _ask((accounts) async {
        // من غيّر كلمة مروره الآن أخرجه ذلك من حسابه، فيدخل من جديد.
        account?.method == SignInMethod.google
            ? await accounts.confirmIdentity('')
            : await accounts.signInWithEmail(
                account?.email ?? '', _password.text);
        if (mounted) context.pushReplacement('/parent/pin?confirmed=1');
      });

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider).valueOrNull;
    final google = account?.method == SignInMethod.google;
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(title: const Text('نسيت الرمز؟')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'أكّد حسابك أولًا، ثم اختر رمزًا جديدًا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              if (account?.email case final email?)
                EmailLine(email, centered: true),
              const SizedBox(height: 16),
              if (!google)
                TextField(
                  key: const Key('account_password'),
                  controller: _password,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'كلمة مرور الحساب',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              const SizedBox(height: 12),
              if (_said case final said?) ...[
                said,
                const SizedBox(height: 12),
              ],
              GoldButton(
                key: const Key('confirm_account'),
                label: _busy
                    ? '...'
                    : google
                        ? 'أكّد بحساب جوجل'
                        : 'متابعة',
                onPressed: _busy || !google && _password.text.isEmpty
                    ? null
                    : () => _confirm(account),
              ),
              if (!google)
                TextButton(
                  key: const Key('forgot_password'),
                  onPressed: _busy
                      ? null
                      : () => _ask(
                          (accounts) =>
                              accounts.sendPasswordReset(account?.email ?? ''),
                          done: 'أرسلنا رابط تغيير كلمة المرور إلى بريدك'),
                  child: const Text('نسيت كلمة المرور'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
