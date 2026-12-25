import 'dart:io';
import 'dart:typed_data';

/// الحروف التي يرسمها كل خط من خطوط التطبيق بكل أوزانه.
final appGlyphs = {
  'Baloo': [
    for (final w in [400, 500, 600, 700, 800])
      _glyphs('assets/fonts/BalooBhaijaan2-$w.ttf')
  ].reduce((a, b) => a.intersection(b)),
  'AmiriQuran': _glyphs('assets/fonts/AmiriQuran-Regular.ttf'),
};

/// حروف [text] التي ليست في الخط [family]، فيرسمها الهاتف بخطه، أو مربعًا إن لم
/// يعرفها. ولا تُحسب الرموز (لها صور)، ولا ما لا يُرسم أصلًا.
Iterable<String> notDrawn(String text, String family) => text.runes
    .where((c) => c > 0x20 && !_unseen.contains(c))
    .where((c) => !appGlyphs[family]!.contains(c))
    .map((c) => 'U+${c.toRadixString(16).toUpperCase()}');

/// علامات اتجاه الكلام ووصل الرموز، ومكان صورة داخل الكلام.
const _unseen = {
  0xA0,
  0x200B,
  0x200C,
  0x200D,
  0x200E,
  0x200F,
  0xFE0F,
  0xFEFF,
  0xFFFC,
};

/// جدول cmap من ملف الخط: كل حرف له فيه رسم.
Set<int> _glyphs(String path) {
  final b = ByteData.sublistView(File(path).readAsBytesSync());
  final out = <int>{};
  for (var t = 12; t < 12 + 16 * b.getUint16(4); t += 16) {
    if (b.getUint32(t) != 0x636D6170) continue; // cmap
    final cmap = b.getUint32(t + 8);
    for (var i = 0; i < b.getUint16(cmap + 2); i++) {
      final at = cmap + b.getUint32(cmap + 4 + 8 * i + 4);
      switch (b.getUint16(at)) {
        case 4:
          final segments = b.getUint16(at + 6);
          final ends = at + 14, starts = ends + segments + 2;
          final deltas = starts + segments, ranges = deltas + segments;
          for (var s = 0; s < segments; s += 2) {
            final from = b.getUint16(starts + s);
            for (var c = from; c <= b.getUint16(ends + s) && c != 0xFFFF; c++) {
              final range = b.getUint16(ranges + s);
              final glyph = range == 0
                  ? (c + b.getUint16(deltas + s)) & 0xFFFF
                  : b.getUint16(ranges + s + range + 2 * (c - from));
              if (glyph != 0) out.add(c);
            }
          }
        case 12:
          for (var g = 0; g < b.getUint32(at + 12); g++) {
            final group = at + 16 + 12 * g;
            for (var c = b.getUint32(group); c <= b.getUint32(group + 4); c++) {
              out.add(c);
            }
          }
      }
    }
  }
  return out;
}
