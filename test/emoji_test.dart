import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/emoji_finder.dart';

/// الرموز يرسمها التطبيق بصوره لا بخط الهاتف: خط كل هاتف يرسمها بشكل، والقديم
/// لا يعرف الجديد منها فيظهر مكانها مربع فارغ.

final _code = [
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart') && !f.path.endsWith('.g.dart')) f
];

Iterable<String> _strings(Object? json) => switch (json) {
      final Map<String, dynamic> m => m.values.expand(_strings),
      final List<dynamic> l => l.expand(_strings),
      final String s => [s],
      _ => const [],
    };

/// رموز [text] التي لا صورة لها في التطبيق.
Iterable<String> _noPicture(String text) =>
    text.characters.where((c) => isEmoji(c) && emojiAsset(c) == null);

void main() {
  test('every emoji in the content and the code has its picture', () {
    final missing = <String, String>{};
    for (final f in Directory('assets/content').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      for (final s in _strings(jsonDecode(f.readAsStringSync()))) {
        for (final e in _noPicture(s)) {
          missing[e] ??= f.path;
        }
      }
    }
    for (final f in _code) {
      for (final line in f.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final e in _noPicture(line)) {
          missing[e] ??= f.path;
        }
      }
    }
    expect(missing, isEmpty, reason: 'شغّل tool/emoji3d.py');
  });

  test('the letters drawn on the keys are ours, not «abc»', () {
    // بصمات المفاتيح كما تأتي من الحزمة: عليها حروف لاتينية.
    const latin = {
      '🔠': '0d158e72a7731f6c1ac8ddd23db6a83bc81c1bff',
      '🔡': 'bbc042cc89feb323563a7e086fde26a906d394d6',
      '🔤': 'c10fa829d30492022dc16bf56d0b53454b681f41',
    };
    for (final MapEntry(key: sign, value: print) in latin.entries) {
      if (emojiAsset(sign) case final picture?) {
        final drawn = sha1.convert(File(picture).readAsBytesSync());
        expect('$drawn', isNot(print), reason: sign);
      }
    }
  });

  test('no emoji is left to the phone\'s own font', () {
    final literal = RegExp("'([^'\\n]*)'");
    final call = RegExp(r'(\w+)\(');
    final fromData = RegExp(r'\bText\([^,)]*\.(?:emoji|icon|\w+Emoji)\b');
    final flat = <String>[];
    for (final f in _code) {
      final src = f.readAsStringSync();
      for (final m in literal.allMatches(src)) {
        if (!m[1]!.characters.any(isEmoji)) continue;
        final before = src.substring(max(0, m.start - 200), m.start);
        if (call.allMatches(before).lastOrNull?[1] == 'Text') {
          flat.add('${f.path}: ${m[1]}');
        }
      }
      flat.addAll([
        for (final m in fromData.allMatches(src)) '${f.path}: ${m[0]}',
      ]);
    }
    expect(flat, isEmpty, reason: 'EmojiOrText أو EmojiText بدل Text');
  });

  group('a letter beside its picture', () {
    setUpAll(loadAppFont);

    Future<void> show(WidgetTester t, Widget child) => t.pumpWidget(MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SizedBox(width: 300, child: Center(child: child)),
            ),
          ),
        ));

    testWidgets('is drawn with the app\'s picture, on one line', (t) async {
      for (final (text, pictures) in [
        ('ز  🦒', ['🦒']),
        ('🍎🍌✏️', ['🍎', '🍌', '✏️']),
      ]) {
        await show(t, EmojiOrText(text, size: 110));
        final drawn = [
          for (final i in t.widgetList<Image>(find.byType(Image)))
            (i.image as AssetImage).assetName
        ];
        expect(drawn, [for (final p in pictures) emojiAsset(p)]);
        final tops = {
          for (final e in find.byType(Image).evaluate())
            t.getTopLeft(find.byWidget(e.widget)).dy.round()
        };
        expect(tops, hasLength(1), reason: text);
        expect(
            t.getSize(find.byType(EmojiOrText)).width, lessThanOrEqualTo(300));
      }
    });

    testWidgets('reads right to left like the words', (t) async {
      await show(
          t, const EmojiText('🌙  أذكاري', style: TextStyle(fontSize: 20)));
      final text = t.getRect(find.byType(EmojiText));
      final moon = t.getRect(find.byType(Image));
      expect(moon.center.dx, greaterThan(text.center.dx));
    });

    testWidgets('a lone word or a lone picture is as it was', (t) async {
      await show(t, const EmojiOrText('قمر', size: 40));
      expect(find.text('قمر'), findsOneWidget);
      await show(t, const EmojiOrText('🌙', size: 40));
      expect(findEmoji('🌙'), findsOneWidget);
      expect(t.getSize(find.byType(Image)), const Size.square(52));
    });
  });
}
