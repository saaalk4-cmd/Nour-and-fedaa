import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/core/widgets/emoji_assets.g.dart';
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

  test('the letters on the keys and the family are ours', () {
    // بصمات رسوم الحزمة التي وضعنا مكانها رسومنا.
    const theirs = {
      // عليها «abc».
      '🔠': '9f69caf0ef26e28cc11be26381cd8a5b5603a65a',
      '🔡': '445d74b5fd77cc05b32e34abbfaff79b452e5c32',
      '🔤': '5d34386572aa38b9b96ee9e1e370ce638fd31053',
      // الأم فيها بلا حجاب.
      '👨‍👩‍👧': '68e077be092845fd74bcb18f293c7e4ec1388a8f',
      '👨‍👩‍👦': 'ffd93e93f5e4acde3500bbacc520323c6b00c86d',
    };
    for (final MapEntry(key: sign, value: print) in theirs.entries) {
      if (emojiAsset(sign) case final picture?) {
        final drawn = sha1.convert(File(picture).readAsBytesSync());
        expect('$drawn', isNot(print), reason: sign);
      }
    }
  });

  testWidgets('the pictures are sharp when drawn large', (t) async {
    // صورة السؤال 143 نقطة، والهاتف العادي يرسم كل نقطة 2.6 بكسل.
    final blurred = <String, int>{};
    await t.runAsync(() async {
      for (final key in emojiAssets) {
        final file = await ui.ImmutableBuffer.fromUint8List(
            File('assets/emoji/$key.webp').readAsBytesSync());
        final picture = await ui.ImageDescriptor.encoded(file);
        if (picture.width < 256) blurred[key] = picture.width;
        picture.dispose();
      }
    });
    expect(blurred, isEmpty, reason: 'مقاسها في الحزمة 256');
  });

  test('no picture that does not suit a Muslim child', () {
    const unfit = {
      'رموز أديان أخرى وأعيادها':
          '⛪ ✝️ ☦️ 🕍 ✡️ 🔯 🕎 🛕 🕉️ ☸️ ☯️ ⛩️ 🎄 🎅 🤶 🎃',
      'خمر وخنزير وقمار ودخان':
          '🍷 🍺 🍻 🥂 🍾 🍸 🍹 🥃 🍶 🐷 🐖 🐽 🥓 🎰 🃏 🚬',
      'سحر وتنجيم': '🔮 🧿 🧙 🧛 🧟 👻 😈 👿',
      'رجل وامرأة متشابكا الأيدي وما فوقها': '👫 👬 👭 💏 💑 💋',
      'امرأة بلا حجاب، ومكانها 🧕': '👩 👱‍♀️ 👩‍🦰 👩‍🦱 👸 👰 💃 👯 👙 🩱',
    };
    // لا تبقى في القائمة إلا صور ما يستعمله التطبيق (tool/emoji3d.py).
    final found = {
      for (final MapEntry(key: why, value: signs) in unfit.entries)
        for (final sign in signs.split(' '))
          if (emojiAsset(sign) != null) sign: why,
    };
    expect(found, isEmpty);
  });

  test('no emoji is left to the phone\'s own font', () {
    final literal = RegExp("'([^'\\n]*)'");
    // اسم ما يقع الكلام بين قوسيه، ولو سبقه شرط فيه أقواس أُغلقت.
    String? inside(String src, int at) {
      var closed = 0;
      for (var i = at - 1; i >= 0; i--) {
        if (src[i] == ')') closed++;
        if (src[i] == '(' && closed-- == 0) {
          return RegExp(r'\w+$').stringMatch(src.substring(max(0, i - 40), i));
        }
      }
      return null;
    }

    final fromData = RegExp(r'\bText\([^,)]*\.(?:emoji|icon|\w+Emoji)\b');
    final flat = <String>[];
    for (final f in _code) {
      final src = f.readAsStringSync();
      for (final m in literal.allMatches(src)) {
        if (!m[1]!.characters.any(isEmoji)) continue;
        if (inside(src, m.start) == 'Text') {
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
