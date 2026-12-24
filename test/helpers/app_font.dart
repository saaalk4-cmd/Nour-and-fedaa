import 'dart:io';

import 'package:flutter/services.dart';

/// يحمّل خط التطبيق نفسه، فتكون مقاسات الكلام في الاختبار كما على الجهاز
/// (خط الاختبارات الافتراضي مربّع: كل حرف بعرض السطر).
Future<void> loadAppFont() => (FontLoader('Baloo')
      ..addFont(Future.value(ByteData.sublistView(
          File('assets/fonts/BalooBhaijaan2-800.ttf').readAsBytesSync()))))
    .load();
