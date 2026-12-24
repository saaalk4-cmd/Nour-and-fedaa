import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:buraq/data/quran/quran_client.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// يلاحظ بأي شهادات يفتح التطبيق اتصاله.
class _Opened extends HttpOverrides {
  final trust = <SecurityContext?>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    trust.add(context);
    return super.createHttpClient(context);
  }
}

void main() {
  test('the text and the recitation both open with the certificate', () {
    final opened = _Opened();
    HttpOverrides.runWithHttpOverrides(() {
      AlQuranCloudSource();
      AyahAudioCache();
    }, opened);
    expect(opened.trust, [same(quranTrust), same(quranTrust)]);
  });

  test('the certificate is the genuine ISRG Root X1', () {
    final der = base64.decode(
        kIsrgRootX1.split('\n').where((l) => !l.startsWith('-----')).join());
    // البصمة كما تنشرها Let's Encrypt.
    expect(sha256.convert(der).toString(),
        '96bcec06264976f37460779acf28c5a7cfe8a3c0aae11a8ffcee05c0bddf08c6');
  });
}
