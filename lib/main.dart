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
  try {
    Sfx.enabled = await SettingsRepository().sfxEnabled();
  } catch (_) {/* الافتراضي: مفعّلة */}
  var firebaseReady = false;
  final options = DefaultFirebaseOptions.currentPlatform;
  if (options != null) {
    try {
      await Firebase.initializeApp(options: options);
      firebaseReady = true;
    } catch (e) {
      // التطبيق يعمل بالوضع المحلي إن تعذّرت التهيئة.
      debugPrint('Firebase init failed: $e');
    }
  }
  runApp(ProviderScope(
    overrides: [firebaseReadyProvider.overrideWithValue(firebaseReady)],
    child: const BuraqApp(),
  ));
}
