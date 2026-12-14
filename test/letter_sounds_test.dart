import 'dart:convert';
import 'dart:io';

import 'package:buraq/domain/letter_sounds.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every letter has its own clip, from the buraem letter lessons', () {
    final clips =
        jsonDecode(File('tool/buraem_year_clips.json').readAsStringSync())
            as Map<String, dynamic>;
    final textOf = {
      for (final c in clips.values.cast<Map<String, dynamic>>())
        c['path'] as String: c['text'] as String,
    };
    const fatha = 'َ';
    for (final l in arabicLetters) {
      final path = letterSoundClip(l);
      expect(path, isNotNull, reason: l);
      expect(File(path!).existsSync(), isTrue, reason: path);
      // النص المنطوق فيه صوت الحرف نفسه بالفتحة: «بَطَّةٌ... بَ، بَ، بَ».
      final sound = l == 'ا' ? 'أ$fatha' : '$l$fatha';
      expect(textOf[path], contains('... $sound، $sound، $sound.'),
          reason: '$l → $path');
    }
    expect(letterSoundClips.values.toSet(), hasLength(arabicLetters.length));
    expect(letterSoundClip('x'), isNull);
  });
}
