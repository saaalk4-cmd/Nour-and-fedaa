import 'dart:convert';
import 'dart:io';

import 'package:buraq/domain/lesson.dart';
import 'package:flutter_test/flutter_test.dart';

/// دروس رمضان: وافق عليها المراجع (ورقة المراجعة 6) فبقت جوه التطبيق،
/// وكل درس فيه حديث موجود محليًا.
void main() {
  final lessons = [
    for (final f in Directory('assets/content/lessons').listSync())
      if (f is File && f.uri.pathSegments.last.startsWith('r_'))
        Lesson.fromJsonString(f.readAsStringSync())
  ];

  test('nine approved lessons, three per band above toddlers, no drafts left',
      () {
    expect(lessons, hasLength(9));
    final bands = <String, int>{};
    for (final l in lessons) {
      expect(l.contentVerified, isTrue, reason: l.id);
      expect(l.sourceNote, contains('ورقة المراجعة 6'), reason: l.id);
      expect(l.section, 'ramadan');
      bands[l.band.name] = (bands[l.band.name] ?? 0) + 1;
    }
    expect(bands, {'atfal': 3, 'nashia': 3, 'murahiqun': 3});
    final drafts = Directory('content/drafts/ramadan');
    if (drafts.existsSync()) {
      expect(drafts.listSync().where((f) => f.path.endsWith('.json')), isEmpty);
    }
  });

  test('every lesson has a hadith step and it exists locally', () {
    for (final l in lessons) {
      final texts = [
        for (final s in l.steps)
          if (s.type == StepType.hadith)
            (jsonDecode(File('assets/content/hadith/${s.hadith}.json')
                .readAsStringSync()) as Map)['matn'] as String
      ];
      expect(texts, isNotEmpty, reason: l.id);
      for (final t in texts) {
        expect(t.trim(), isNotEmpty, reason: l.id);
      }
    }
  });
}
