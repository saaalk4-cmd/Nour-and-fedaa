import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// يجمع كل قيمة "audio" (و"end_audio" لنهاية القصة) في ملف محتوى، على أي عمق.
void _collect(Object? node, List<String> out) {
  if (node is Map) {
    for (final k in const ['audio', 'end_audio']) {
      if (node[k] case final String a) out.add(a);
    }
    for (final v in node.values) {
      _collect(v, out);
    }
  } else if (node is List) {
    for (final v in node) {
      _collect(v, out);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // المقطع المربوط بالمحتوى إن لم يكن ضمن أصول pubspec.yaml لا يدخل في حزمة
  // التطبيق فيسكت زر السماعة. كل مجلد صوت جديد (مثل assets/audio/nashia2/)
  // يجب أن يُعلن هناك.
  test('every audio linked in content JSON is a bundled asset', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    final files = assets
        .where((a) => a.startsWith('assets/content/') && a.endsWith('.json'))
        .toList();
    expect(files, isNotEmpty);
    final missing = <String>{};
    var linked = 0;
    for (final f in files) {
      final paths = <String>[];
      _collect(jsonDecode(await rootBundle.loadString(f)), paths);
      linked += paths.length;
      for (final p in paths) {
        if (!assets.contains(p)) missing.add('$f → $p');
      }
    }
    expect(missing, isEmpty, reason: '${missing.length} مقطعًا خارج الأصول');
    expect(linked, greaterThan(1000));
  });
}
