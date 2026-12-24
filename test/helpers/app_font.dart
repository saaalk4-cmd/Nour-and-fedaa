import 'dart:io';

import 'package:flutter/services.dart';

/// يحمّل خطوط التطبيق نفسها بأوزانها، فتكون مقاسات الكلام في الاختبار كما على
/// الجهاز (خط الاختبارات الافتراضي مربّع: كل حرف بعرض السطر).
Future<void> loadAppFont() => Future.wait([
      _load('Baloo', [
        for (final w in [400, 500, 600, 700, 800]) 'BalooBhaijaan2-$w'
      ]),
      _load('AmiriQuran', ['AmiriQuran-Regular']),
    ]);

Future<void> _load(String family, List<String> files) {
  final font = FontLoader(family);
  for (final f in files) {
    font.addFont(Future.value(
        ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
  }
  return font.load();
}
