import 'dart:convert';
import 'dart:io';

import 'package:buraq/domain/lesson.dart';
import 'package:flutter_test/flutter_test.dart';

/// دروس الأقسام الجديدة: مسودات برّه التطبيق لحد موافقة المراجع،
/// وأحاديثها موجودة محليًا، والإجابة الصحيحة مش دايمًا في نفس المكان.
void main() {
  final drafts = [
    for (final f in Directory('content/drafts/sections').listSync())
      if (f is File && f.path.endsWith('.json'))
        Lesson.fromJsonString(f.readAsStringSync())
  ];

  test('40 drafts in the four free sections, none bundled', () {
    expect(drafts, hasLength(40));
    final bands = <String, int>{};
    for (final l in drafts) {
      expect(l.contentVerified, isFalse, reason: l.id);
      expect(['aqeedah', 'prayer', 'adhkar', 'akhlaq'], contains(l.section));
      expect(File('assets/content/lessons/${l.id}.json').existsSync(), isFalse);
      bands[l.band.name] = (bands[l.band.name] ?? 0) + 1;
    }
    expect(bands, {'atfal': 8, 'nashia': 16, 'murahiqun': 16});
  });

  test('every hadith exists and answers are spread across positions', () {
    final positions = <int>{};
    for (final l in drafts) {
      final hadiths = [
        for (final s in l.steps)
          if (s.type == StepType.hadith) s.hadith!
      ];
      // ترتيب الصلوات (إجماع) بلا حديث، وأسئلته منسوخة من درس متوافق عليه.
      if (l.sourceType != 'scholars') expect(hadiths, isNotEmpty, reason: l.id);
      for (final h in hadiths) {
        final j =
            jsonDecode(File('assets/content/hadith/$h.json').readAsStringSync())
                as Map;
        expect(j['url'], startsWith('https://sunnah.com/bukhari:'));
      }
      for (final s in l.steps) {
        if (s.type == StepType.choose) positions.add(s.answer);
      }
    }
    expect(positions, containsAll([0, 1, 2]));
  });

  test('the five-prayers picture game copies the approved lesson', () {
    Map<String, dynamic> read(String p) =>
        jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
    final draft = read('content/drafts/sections/ax_salah_order.json');
    final five = read('assets/content/lessons/a_salah_five.json');
    expect(five['content_verified'], isTrue);
    final fiveSteps = (five['steps'] as List).cast<Map<String, dynamic>>();
    final approved = fiveSteps.map(jsonEncode).toSet();
    final steps = (draft['steps'] as List).cast<Map<String, dynamic>>();
    for (final s in steps.where((s) => s['type'] == 'choose')) {
      expect(approved, contains(jsonEncode(s)));
    }
    final order = steps.first;
    expect(order['type'], 'order');
    final names = {
      for (final s in fiveSteps) ...((s['options'] as List?) ?? const [])
    };
    expect(names, containsAll(order['items'] as List));
    expect(order['pictures'], hasLength((order['items'] as List).length));
    expect(draft['audio_license'], five['audio_license']);
  });
}
