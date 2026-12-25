import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/code_words.dart';
import 'helpers/font_glyphs.dart';

/// كل كلام التطبيق بخطه: حرف ليس فيه يرسمه كل هاتف بخط مختلف وسط الكلمة، ومن
/// لا يعرفه يرسم مربعًا فارغًا.

Iterable<String> _strings(Object? json) => switch (json) {
      final Map<String, dynamic> m => m.values.expand(_strings),
      final List<dynamic> l => l.expand(_strings),
      final String s => [s],
      _ => const [],
    };

/// ما ليس في خط التطبيق من [text] بعد أن تأخذ الرموز صورها.
Iterable<String> _missing(String text) =>
    notDrawn(text.characters.where((c) => !isEmoji(c)).join(), 'Baloo');

void main() {
  test('the app\'s font has every letter of the content', () {
    final missing = <String, String>{};
    for (final f in Directory('assets/content').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      for (final s in _strings(jsonDecode(f.readAsStringSync()))) {
        for (final c in _missing(s)) {
          missing[c] ??= '${f.path}: $s';
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('and of the words written in the code', () {
    expect({
      for (final (at, text) in codeWords())
        if (_missing(text).isNotEmpty)
          at: '${_missing(text).join(' ')} في $text'
    }, isEmpty);
  });

  test('and of the surah names as the Quran source writes them', () {
    final names =
        (jsonDecode(File('test/fixtures/alquran_names.json').readAsStringSync())
                as Map)
            .cast<String, String>();
    expect(names, hasLength(114));
    expect({
      for (final MapEntry(key: n, value: name) in names.entries)
        if (_missing(name).isNotEmpty) n: _missing(name).join(' ')
    }, isEmpty);
  });
}
