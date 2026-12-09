import 'dart:convert';
import 'dart:io';

import 'package:buraq/domain/lesson.dart';
import 'package:flutter_test/flutter_test.dart';

/// دروس الأقسام: وافق عليها المراجع (ورقة المراجعة 7) فبقت جوه التطبيق،
/// وأحاديثها موجودة محليًا، والإجابة الصحيحة مش دايمًا في نفس المكان.
void main() {
  final lessons = [
    for (final f in Directory('assets/content/lessons').listSync())
      if (f is File &&
          RegExp(r'^[anm]x_.*\.json$').hasMatch(f.uri.pathSegments.last))
        Lesson.fromJsonString(f.readAsStringSync())
  ];

  test('40 approved lessons in the four free sections, no drafts left', () {
    expect(lessons, hasLength(40));
    final index = {
      for (final e in (jsonDecode(
              File('assets/content/lesson_index.json').readAsStringSync())
          as Map)['lessons'] as List)
        (e as List).first as String
    };
    final bands = <String, int>{};
    for (final l in lessons) {
      expect(l.contentVerified, isTrue, reason: l.id);
      expect(l.sourceNote, contains('ورقة المراجعة 7'), reason: l.id);
      expect(['aqeedah', 'prayer', 'adhkar', 'akhlaq'], contains(l.section));
      expect(index, contains(l.id));
      bands[l.band.name] = (bands[l.band.name] ?? 0) + 1;
    }
    expect(bands, {'atfal': 8, 'nashia': 16, 'murahiqun': 16});
    final drafts = Directory('content/drafts/sections');
    if (drafts.existsSync()) {
      expect(drafts.listSync().where((f) => f.path.endsWith('.json')), isEmpty);
    }
  });

  test('every hadith exists and answers are spread across positions', () {
    final positions = <int>{};
    for (final l in lessons) {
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
    final game = read('assets/content/lessons/ax_salah_order.json');
    final five = read('assets/content/lessons/a_salah_five.json');
    expect(five['content_verified'], isTrue);
    final fiveSteps = (five['steps'] as List).cast<Map<String, dynamic>>();
    final approved = fiveSteps.map(jsonEncode).toSet();
    final steps = (game['steps'] as List).cast<Map<String, dynamic>>();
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
    expect(game['audio_license'], five['audio_license']);
  });
}
