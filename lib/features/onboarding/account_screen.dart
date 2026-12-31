import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/lantern_note.dart';
import '../../core/widgets/password_field.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/models/parent_account.dart';
import '../../data/providers.dart';
import '../../data/repositories/account_repository.dart';
import '../lesson/lesson_backdrop.dart';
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

  /// دخل حسابه، ولم يصل منه أطفاله.
  bool _alone = false;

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
    }, empty: _newAccount);
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _said = null;
    });
    await _run(() => ref.read(accountRepositoryProvider).signInWithGoogle());
  }

  /// يكمّل بعد أي طريقة دخول: يحدّث الحساب، ويروح لرمز ولي الأمر. و[empty]: حساب جديد
  /// لا أحد فيه بعد.
  Future<void> _run(Future<ParentAccount> Function() signIn,
      {bool empty = false}) async {
    final app = ref.app;
    try {
      await signIn();
      app.invalidate(accountProvider);
      await app.read(accountProvider.future);
      final came = app.read(familySyncProvider.future);
      // هاتف جديد لحساب قديم: ملفات الأطفال وتقدّمهم في السحابة، فينتظرها.
      final alone = !empty &&
          app.read(syncServiceProvider) != null &&
          (await app.read(childRepositoryProvider).all()).isEmpty &&
          !await came.timeout(const Duration(seconds: 10),
              onTimeout: () => false);
      if (!mounted) return;
      alone ? setState(() => _alone = true) : context.go('/onboarding/pin');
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

  /// يصلون وحدهم حين يعود الإنترنت، أو يكمل بدونهم.
  Widget _withoutThem() {
    ref.listen(familySyncProvider, (_, now) {
      if (!now.isLoading && now.value == true) context.go('/onboarding/pin');
    });
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LessonBackdrop(
        child: LanternNote(
          'لم تصل ملفات أطفالك بعد',
          line: 'دخلت إلى حسابك. تأكد من اتصال هاتفك بالإنترنت، ثم حاول مرة '
              'أخرى.',
          sign: Icons.wifi_off_rounded,
          button: Column(
            children: [
              AgainButton(
                tapKey: const Key('family_again'),
                trying: ref.watch(familySyncProvider).isLoading,
                onTap: () => ref.invalidate(familySyncProvider),
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('go_on_without'),
                onPressed: () => context.go('/onboarding/pin'),
                child: const Text('أكمل الآن بدونها'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_alone) return _withoutThem();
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
                  color: AppColors.navy.withValues(alpha: 0.72),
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
