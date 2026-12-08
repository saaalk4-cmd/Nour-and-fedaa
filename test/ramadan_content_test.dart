import 'dart:convert';
import 'dart:io';

import 'package:buraq/domain/lesson.dart';
import 'package:flutter_test/flutter_test.dart';

/// دروس رمضان: مسودات برّه التطبيق لحد موافقة المراجع، وأحاديثها موجودة محليًا،
/// والمراجع يتأكد إن كل إجابة من نص الحديث (ورقة المراجعة).
void main() {
  final drafts = Directory('content/drafts/ramadan')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList();

  test('nine drafts, three per band above toddlers, none bundled', () {
    expect(drafts, hasLength(9));
    final bands = <String, int>{};
    for (final f in drafts) {
      final l = Lesson.fromJsonString(f.readAsStringSync());
      expect(l.contentVerified, isFalse);
      expect(l.section, 'ramadan');
      bands[l.band.name] = (bands[l.band.name] ?? 0) + 1;
      expect(File('assets/content/lessons/${l.id}.json').existsSync(), isFalse);
    }
    expect(bands, {'atfal': 3, 'nashia': 3, 'murahiqun': 3});
  });

  test('every draft has a hadith step and it exists locally', () {
    String bare(String t) =>
        t.replaceAll(RegExp('[ً-ْٰـ]'), '').replaceAll(RegExp('[أإآ]'), 'ا');
    for (final f in drafts) {
      final l = Lesson.fromJsonString(f.readAsStringSync());
      final texts = [
        for (final s in l.steps)
          if (s.type == StepType.hadith)
            bare((jsonDecode(File('assets/content/hadith/${s.hadith}.json')
                .readAsStringSync()) as Map)['matn'] as String)
      ];
      expect(texts, isNotEmpty, reason: l.id);
    }
  });
}
