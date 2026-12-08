import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// الفهرس لازم يطابق ملفات الدروس بالظبط، وإلا الدرس الجديد مش هيظهر في قسمه.
/// لو الاختبار ده وقع: شغّل `python3 tool/lesson_index.py`.
void main() {
  test('lesson_index.json matches the lesson files', () {
    final index =
        (jsonDecode(File('assets/content/lesson_index.json').readAsStringSync())
            as Map)['lessons'] as List;
    final files = Directory('assets/content/lessons')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final expected = [
      for (final f in files)
        if (jsonDecode(f.readAsStringSync()) case final Map j)
          [
            f.uri.pathSegments.last.replaceAll('.json', ''),
            j['section'],
            j['band']
          ]
    ];
    expect(index, expected,
        reason: 'الفهرس قديم: شغّل python3 tool/lesson_index.py');
  });
}
