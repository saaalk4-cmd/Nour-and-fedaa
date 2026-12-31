import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/feedback/sfx.dart';
import 'core/widgets/friendly_error.dart';
import 'data/providers.dart';
import 'data/repositories/settings_repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installFriendlyErrors();
  LicenseRegistry.addLicense(() async* {
    for (final f in ['BalooBhaijaan2', 'AmiriQuran']) {
      yield LicenseEntryWithLineBreaks(
          [f], await rootBundle.loadString('assets/fonts/OFL-$f.txt'));
    }
  });
  // يبدأ مع قراءة الإعدادات، فلا ينتظر أحدهما الآخر.
  final firebase = _startFirebase();
  var calm = false;
  var big = false;
  try {
    final settings = SettingsRepository();
    calm = await settings.calmMode();
    big = await settings.bigText();
    Sfx.enabled = await settings.sfxEnabled() && !calm;
  } catch (_) {/* الافتراضي: مفعّلة */}
  final firebaseReady = await firebase;
  runApp(ProviderScope(
    overrides: [
      firebaseReadyProvider.overrideWithValue(firebaseReady),
      calmModeProvider.overrideWith((_) => calm),
      bigTextProvider.overrideWith((_) => big),
    ],
    child: const BuraqApp(),
  ));
}

Future<bool> _startFirebase() async {
  final options = DefaultFirebaseOptions.currentPlatform;
  if (options == null) return false;
  try {
    await Firebase.initializeApp(options: options);
    return true;
  } catch (e) {
    // التطبيق يعمل بالوضع المحلي إن تعذّرت التهيئة.
    debugPrint('Firebase init failed: $e');
    return false;
  }
}
