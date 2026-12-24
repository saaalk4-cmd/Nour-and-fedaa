import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../firebase_options.dart';

import '../models/parent_account.dart';
import 'settings_repository.dart';

/// خطأ حساب برسالة عربية جاهزة للعرض.
class AccountException implements Exception {
  const AccountException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// واجهة حساب ولي الأمر.
abstract class AccountRepository {
  /// هل هذا حساب حقيقي (Firebase) أم وضع تجريبي محلي؟
  bool get isReal;

  Future<ParentAccount?> current();
  Future<ParentAccount> signUpWithEmail(String email, String password);
  Future<ParentAccount> signInWithEmail(String email, String password);
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// هل زر «الدخول بحساب جوجل» متاح؟ (Firebase شغّال ومعرّف العميل مضبوط)
  bool get supportsGoogle;

  /// دخول أو إنشاء حساب بحساب جوجل. الحساب الجديد يُنشأ تلقائيًا أول مرة.
  Future<ParentAccount> signInWithGoogle();

  /// يتأكد إن ولي الأمر هو اللي ماسك الجهاز قبل حذف الحساب:
  /// حساب البريد بكلمة المرور، وحساب جوجل باختيار حساب جوجل من جديد.
  Future<void> confirmIdentity(String password);

  /// يحذف حساب الدخول نفسه (بعد حذف البيانات).
  Future<void> deleteAccount();
}

/// طريقة الدخول من مزوّدي الحساب في Firebase: جوجل لو الحساب مربوط بجوجل
/// ومن غير كلمة مرور، وإلا البريد.
SignInMethod methodFromProviders(Iterable<String> providerIds) {
  final ids = providerIds.toSet();
  return ids.contains('google.com') && !ids.contains('password')
      ? SignInMethod.google
      : SignInMethod.email;
}

/// حساب حقيقي عبر Firebase Auth (بريد وكلمة مرور، أو حساب جوجل).
class FirebaseAccountRepository implements AccountRepository {
  FirebaseAccountRepository({FirebaseAuth? auth, String? googleClientId})
      : _auth = auth ?? FirebaseAuth.instance,
        _googleClientId = googleClientId ?? kGoogleWebClientId;

  final FirebaseAuth _auth;
  final String _googleClientId;
  static Future<void>? _googleInit;

  @override
  bool get isReal => true;

  @override
  bool get supportsGoogle => _googleClientId.isNotEmpty;

  ParentAccount _map(User u) => ParentAccount(
      method: methodFromProviders(u.providerData.map((p) => p.providerId)),
      email: u.email,
      uid: u.uid);

  /// يفتح نافذة اختيار حساب جوجل ويرجّع بيانات الدخول لـFirebase.
  Future<AuthCredential> _googleCredential() async {
    if (!supportsGoogle) {
      throw const AccountException('الدخول بجوجل غير مفعّل في التطبيق بعد');
    }
    final g = GoogleSignIn.instance;
    _googleInit ??= g.initialize(serverClientId: _googleClientId);
    try {
      await _googleInit;
      final acc = await g.authenticate();
      final idToken = acc.authentication.idToken;
      if (idToken == null) {
        throw const AccountException('تعذّر الدخول بجوجل، حاول مرة أخرى');
      }
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      throw AccountException(googleErrorMessage(e.code));
    }
  }

  @override
  Future<ParentAccount?> current() async {
    final u = _auth.currentUser;
    return u == null ? null : _map(u);
  }

  @override
  Future<ParentAccount> signUpWithEmail(String email, String password) =>
      _guard(() async {
        final c = await _auth.createUserWithEmailAndPassword(
            email: email, password: password);
        return _map(c.user!);
      });

  @override
  Future<ParentAccount> signInWithEmail(String email, String password) =>
      _guard(() async {
        final c = await _auth.signInWithEmailAndPassword(
            email: email, password: password);
        return _map(c.user!);
      });

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<ParentAccount> signInWithGoogle() => _guard(() async {
        final c = await _auth.signInWithCredential(await _googleCredential());
        return _map(c.user!);
      });

  @override
  Future<void> signOut() async {
    final wasGoogle = _auth.currentUser != null &&
        _map(_auth.currentUser!).method == SignInMethod.google;
    await _auth.signOut();
    // عشان المرة الجاية تظهر قائمة الحسابات من جديد بدل الدخول بنفس الحساب.
    if (wasGoogle && supportsGoogle) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {/* الخروج من Firebase هو المهم */}
    }
  }

  @override
  Future<void> confirmIdentity(String password) => _guard(() async {
        final u = _auth.currentUser;
        if (u == null) throw const AccountException('لا يوجد حساب مسجّل');
        if (_map(u).method == SignInMethod.google) {
          await u.reauthenticateWithCredential(await _googleCredential());
          return;
        }
        if (u.email == null) throw const AccountException('لا يوجد حساب مسجّل');
        await u.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: u.email!, password: password));
      });

  @override
  Future<void> deleteAccount() => _guard(() async {
        await _auth.currentUser?.delete();
      });

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on FirebaseAuthException catch (e) {
      throw AccountException(authErrorMessage(e.code));
    }
  }
}

/// رسائل عربية لأخطاء Firebase Auth الشائعة.
String authErrorMessage(String code) => switch (code) {
      'invalid-email' => 'البريد الإلكتروني غير صحيح',
      'email-already-in-use' => 'هذا البريد مسجّل بالفعل، اختر «لدي حساب»',
      'weak-password' => 'كلمة المرور ضعيفة، استخدم 6 أحرف على الأقل',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' =>
        'البريد أو كلمة المرور غير صحيحة',
      'user-disabled' => 'هذا الحساب موقوف',
      'too-many-requests' => 'محاولات كثيرة، حاول بعد قليل',
      'network-request-failed' => 'لا يوجد اتصال بالإنترنت',
      'operation-not-allowed' => 'الدخول بالبريد غير متاح الآن',
      'requires-recent-login' =>
        'لأمان حسابك سجّل الخروج ثم ادخل من جديد وأعد المحاولة',
      'account-exists-with-different-credential' =>
        'هذا البريد مسجّل بكلمة مرور، ادخل بالبريد وكلمة المرور',
      'user-mismatch' => 'اختر حساب جوجل نفسه الذي دخلت به',
      _ => 'تعذّر إتمام العملية، حاول مرة أخرى',
    };

/// رسائل عربية لأخطاء نافذة حساب جوجل.
String googleErrorMessage(GoogleSignInExceptionCode code) => switch (code) {
      GoogleSignInExceptionCode.canceled => 'لم يتم اختيار حساب جوجل',
      GoogleSignInExceptionCode.interrupted =>
        'انقطع الدخول بجوجل، حاول مرة أخرى',
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        'الدخول بجوجل غير متاح الآن، ادخل بالبريد وكلمة المرور',
      GoogleSignInExceptionCode.uiUnavailable =>
        'لا يمكن فتح نافذة جوجل على هذا الجهاز',
      _ => 'تعذّر الدخول بجوجل، حاول مرة أخرى',
    };

/// وضع تجريبي محلي (حين لا يتوفر Firebase، مثل الاختبارات). لا يتحقق من أحد.
class LocalAccountRepository implements AccountRepository {
  LocalAccountRepository(this._settings);

  final SettingsRepository _settings;

  static const _kMethod = 'account_method';
  static const _kEmail = 'account_email';

  @override
  bool get isReal => false;

  @override
  Future<ParentAccount?> current() async {
    final m = await _settings.read(_kMethod);
    if (m == null) return null;
    return ParentAccount(
        method: SignInMethod.email, email: await _settings.read(_kEmail));
  }

  Future<ParentAccount> _save(String email) async {
    await _settings.write(_kMethod, SignInMethod.email.name);
    await _settings.write(_kEmail, email);
    return ParentAccount(method: SignInMethod.email, email: email);
  }

  @override
  Future<ParentAccount> signUpWithEmail(String email, String password) =>
      _save(email);

  @override
  Future<ParentAccount> signInWithEmail(String email, String password) =>
      _save(email);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  bool get supportsGoogle => false;

  @override
  Future<ParentAccount> signInWithGoogle() async =>
      throw const AccountException('الدخول بجوجل غير متاح في الوضع التجريبي');

  @override
  Future<void> confirmIdentity(String password) async {}

  @override
  Future<void> deleteAccount() => signOut();

  @override
  Future<void> signOut() async {
    await _settings.remove(_kMethod);
    await _settings.remove(_kEmail);
  }
}
