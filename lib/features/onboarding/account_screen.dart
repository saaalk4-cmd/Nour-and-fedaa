import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/password_field.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/models/parent_account.dart';
import '../../data/providers.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/sync/sync_service.dart';
import 'onboarding_scaffold.dart';

/// تنبيه يظهر ما دام الحساب محليًا (حين لا يتوفر Firebase).
const kLocalAccountNotice = 'وضع تجريبي: الحساب محفوظ على هذا الجهاز فقط.';

/// حساب ولي الأمر: إنشاء حساب أو دخول بالبريد وكلمة المرور.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _newAccount = true;
  bool _busy = false;

  /// ما منعه، أو أن الرابط أُرسل.
  Said? _said;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validate() {
    final e = _email.text.trim();
    if (!e.contains('@') || !e.contains('.'))
      return 'البريد الإلكتروني غير صحيح';
    if (_password.text.length < 6) return 'كلمة المرور 6 أحرف على الأقل';
    return null;
  }

  Future<void> _submit() async {
    if (_validate() case final why?) {
      setState(() => _said = Said(why));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final repo = ref.read(accountRepositoryProvider);
    final email = _email.text.trim();
    await _run(() async {
      final account = await (_newAccount
          ? repo.signUpWithEmail(email, _password.text)
          : repo.signInWithEmail(email, _password.text));
      // يعرض عليه هاتفه أن يحفظ كلمة المرور، فلا ينساها.
      TextInput.finishAutofillContext();
      return account;
    });
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _said = null;
    });
    await _run(() => ref.read(accountRepositoryProvider).signInWithGoogle());
  }

  /// يكمّل بعد أي طريقة دخول: يحدّث الحساب، ويستعيد بيانات الأسرة، ويروح لرمز ولي الأمر.
  Future<void> _run(Future<ParentAccount> Function() signIn) async {
    final app = ref.app;
    try {
      final acc = await signIn();
      app.invalidate(accountProvider);
      await app.read(accountProvider.future);
      // جهاز جديد لحساب قديم: نستعيد ملفات الأطفال وتقدّمهم من السحابة.
      if (acc.uid != null && app.read(firebaseReadyProvider)) {
        try {
          await SyncService(uid: acc.uid!, store: app.read(cloudStoreProvider))
              .pull()
              .timeout(const Duration(seconds: 10));
          app.invalidate(childrenProvider);
        } catch (_) {
          // بلا إنترنت أو خطأ مؤقت: نكمل محليًا، وتُعاد المحاولة عند التشغيل التالي.
        }
      }
      if (mounted) context.go('/onboarding/pin');
    } on AccountException catch (e) {
      if (mounted) setState(() => _said = Said(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final e = _email.text.trim();
    if (!e.contains('@')) {
      setState(() =>
          _said = const Said('اكتب بريدك أولًا ثم اضغط «نسيت كلمة المرور»'));
      return;
    }
    try {
      await ref.read(accountRepositoryProvider).sendPasswordReset(e);
      if (mounted) {
        setState(() => _said =
            const Said('أرسلنا رابط تغيير كلمة المرور إلى بريدك', done: true));
      }
    } on AccountException catch (err) {
      if (mounted) setState(() => _said = Said(err.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(accountRepositoryProvider);
    final isReal = repo.isReal;
    InputDecoration deco(String label, {String? hint}) => InputDecoration(
          labelText: label,
          helperText: hint,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        );

    return OnboardingScaffold(
      title: 'حساب ولي الأمر',
      subtitle: 'أنت من يدير الحساب ويتابع التقدّم',
      child: SingleChildScrollView(
          child: AutofillGroup(
        // وما لم يُقبل لا يُحفظ.
        onDisposeAction: AutofillContextAction.cancel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (repo.supportsGoogle) ...[
              OutlinedButton.icon(
                key: const Key('google_sign_in'),
                onPressed: _busy ? null : _google,
                icon: const Text('G',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF4285F4))),
                label: const Text('الدخول بحساب جوجل',
                    style: TextStyle(fontSize: 18)),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
              ),
              const SizedBox(height: 16),
              const Row(children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('أو بالبريد الإلكتروني'),
                ),
                Expanded(child: Divider()),
              ]),
              const SizedBox(height: 16),
            ],
            SegmentedButton<bool>(
              // علامة ✓ تضيّق المكان على الاسم مع الخط الكبير. واللون يكفي.
              showSelectedIcon: textGrowth(context) < 1.3,
              segments: [
                for (final (value, label) in const [
                  (true, 'حساب جديد'),
                  (false, 'لدي حساب'),
                ])
                  ButtonSegment(
                      value: value,
                      // الاسم على سطرين لا يلمس حافة الزر.
                      label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(label, textAlign: TextAlign.center))),
              ],
              selected: {_newAccount},
              onSelectionChanged: (s) => setState(() {
                _newAccount = s.first;
                _said = null;
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('email_field'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              textDirection: TextDirection.ltr,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email
              ],
              decoration: deco('البريد الإلكتروني'),
            ),
            const SizedBox(height: 12),
            PasswordField(
              key: const Key('password_field'),
              controller: _password,
              autofillHints: [
                _newAccount ? AutofillHints.newPassword : AutofillHints.password
              ],
              decoration: deco('كلمة المرور',
                  hint: _newAccount ? '6 أحرف على الأقل' : null),
              onDone: _busy ? null : _submit,
            ),
            if (_said case final said?) ...[const SizedBox(height: 12), said],
            const SizedBox(height: 16),
            GoldButton(
              label: _busy ? '...' : (_newAccount ? 'إنشاء الحساب' : 'الدخول'),
              onPressed: _busy ? null : _submit,
            ),
            if (!_newAccount)
              TextButton(
                onPressed: _busy ? null : _forgot,
                child: const Text('نسيت كلمة المرور'),
              ),
            if (!isReal) ...[
              const SizedBox(height: 16),
              Text(
                kLocalAccountNotice,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.navy.withValues(alpha: 0.6),
                  fontSize: 14,
                ),
              ),
            ],
          ],
        ),
      )),
    );
  }
}
