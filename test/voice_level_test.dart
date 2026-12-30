import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// صوت الراوي بعلوّ واحد في كل درس وقصة: لا جملة تُسمع بصعوبة بعد جملة عالية، ولا كلام
/// يضيع بجانب رنّة الإجابة. والقياس في tool/voice_levels.tsv، يكتبه tool/voice_level.py.
void main() {
  final measured = {
    for (final line in File('tool/voice_levels.tsv').readAsLinesSync())
      if (line.split('\t')
          case [final file, final mark, final loud, final peak])
        file: (mark, double.parse(loud), double.parse(peak))
  };
  final voices = [
    for (final f in Directory('assets/audio').listSync(recursive: true))
      if (f is File && f.path.endsWith('.mp3')) f
  ];

  test('every voice was measured as it is now', () {
    expect([
      for (final f in voices)
        if ('${sha1.convert(f.readAsBytesSync())}'.substring(0, 12) !=
            measured[f.path]?.$1)
          f.path
    ], isEmpty, reason: 'شغّل: python3 tool/voice_level.py');
    expect(measured, hasLength(voices.length));
  });

  test('every voice is as loud as the others, and no peak is cut', () {
    final off = [
      for (final MapEntry(key: file, value: (_, loud, peak))
          in measured.entries)
        if (loud < -20.5 || loud > -18 || peak > -0.5) '$file: $loud, $peak'
    ];
    expect(off, isEmpty, reason: '${off.length} من ${measured.length}');
  });
}
