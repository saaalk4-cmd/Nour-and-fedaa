import 'dart:convert';
import 'dart:io';

import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/tafsir.dart';
import 'package:buraq/features/lesson/meanings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// عدد آيات سور المنهج في المصحف.
const _ayahs = {
  1: 7,
  78: 40,
  79: 46,
  80: 42,
  81: 29,
  82: 19,
  83: 36,
  84: 25,
  85: 22,
  86: 17,
  87: 19,
  88: 26,
  89: 30,
  90: 20,
  91: 15,
  92: 21,
  93: 11,
  94: 8,
  95: 8,
  96: 19,
  97: 5,
  98: 8,
  99: 8,
  100: 11,
  101: 11,
  102: 8,
  103: 3,
  104: 9,
  105: 5,
  106: 4,
  107: 7,
  108: 3,
  109: 6,
  110: 3,
  111: 5,
  112: 4,
  113: 5,
  114: 6,
};

void main() {
  test('every curriculum surah has its meanings, one per ayah, with source',
      () {
    final used = <int>{};
    for (final f in Directory('assets/content/lessons').listSync()) {
      final j = jsonDecode(File(f.path).readAsStringSync());
      for (final st in j['steps'] as List) {
        // سور الحفظ (خطوة السورة ولعبة ترتيب آياتها)، والآية التي يظهر معناها
        // تحتها في دروس التدبّر؛ الآية دليلًا أو مثالًا في التجويد والفقه لا
        // تحتاج تفسير سورتها كلها.
        if ((st['type'] == 'surah' ||
                st['type'] == 'order' ||
                (st['type'] == 'ayah' && st['meaning'] == true)) &&
            st['surah'] is int &&
            st['surah'] > 0) {
          used.add(st['surah']);
        }
      }
    }
    for (final n in used) {
      final m = SurahMeanings.fromJsonString(
          File('assets/content/tafsir/$n.json').readAsStringSync());
      expect(m.surah, n);
      expect(m.meanings.length, _ayahs[n], reason: 'سورة $n');
      expect(m.source, contains('الميسّر'));
    }
  });

  test('meanings are for 8 and older', () {
    expect(showsMeanings(AgeBand.atfal), isFalse);
    expect(showsMeanings(AgeBand.nashia), isTrue);
    expect(showsMeanings(AgeBand.murahiqun), isTrue);
  });

  testWidgets('the panel opens to show each ayah meaning', (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        meaningsProvider(112).overrideWith((_) async => const SurahMeanings(
            surah: 112, source: 'التفسير الميسّر', meanings: ['أ', 'ب'])),
      ],
      child: const MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: MeaningsPanel(surah: 112, highlight: 2)))),
    ));
    await t.pumpAndSettle();
    expect(find.text('﴿1﴾ أ'), findsNothing);
    await t.tap(find.byKey(const Key('meanings_toggle')));
    await t.pumpAndSettle();
    expect(find.text('﴿1﴾ أ'), findsOneWidget);
    expect(find.text('﴿2﴾ ب'), findsOneWidget);
  });
}
