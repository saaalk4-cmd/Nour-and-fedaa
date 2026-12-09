import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// صفحة في كتاب التلوين: رسمة خطية من كانفا (بلا نص ولا أشخاص) وخريطة
/// مناطقها. الخريطة تُحسب مسبقًا على جهاز التطوير، فالتلوين لمسة واحدة
/// بلا حساب ثقيل على هاتف الطفل.
class ColoringPage {
  const ColoringPage(this.id, this.name);

  final String id;
  final String name;

  String get lines => 'assets/brand/coloring/${id}_lines.webp';
  String get regions => 'assets/brand/coloring/$id.rgn';
}

const coloringPages = <ColoringPage>[
  ColoringPage('mosque', 'المسجد'),
  ColoringPage('lantern', 'الفانوس'),
  ColoringPage('crescent', 'الهلال النائم'),
  ColoringPage('oasis', 'الواحة'),
  ColoringPage('tree', 'شجرة التفاح'),
  ColoringPage('sea', 'البحر'),
  ColoringPage('iftar', 'مائدة الإفطار'),
  ColoringPage('flowers', 'حديقة الزهور'),
];

ColoringPage? coloringPageById(String id) {
  for (final p in coloringPages) {
    if (p.id == id) return p;
  }
  return null;
}

/// ألوان العلبة. الأبيض ممحاة: يرجّع المنطقة بيضاء كالورقة.
const coloringPalette = <int>[
  0xFFE84A4A, // أحمر
  0xFFFF9A3C, // برتقالي
  0xFFFFD43B, // أصفر
  0xFFA6D85A, // أخضر فاتح
  0xFF46A86A, // أخضر
  0xFF2BB3A6, // فيروزي
  0xFF6EC6F0, // سماوي
  0xFF3F7FDB, // أزرق
  0xFF2C3E8C, // كحلي
  0xFF8E63CE, // بنفسجي
  0xFFF58FB5, // وردي
  0xFFFFC9A8, // خوخي
  0xFFE8C99A, // رملي
  0xFF9A6B45, // بني
  0xFFA5A9B4, // رمادي
  0xFFFFFFFF, // ممحاة
];

/// رقم الممحاة في العلبة.
const coloringEraser = 15;

const _paper = 0xFFFFFFFF;

/// خريطة المناطق: لكل بكسل رقم منطقته (1..[count]). البكسلات تحت الخطوط
/// تتبع أقرب منطقة، فاللمسة على خط تلوّن ما بجانبه، واللون يصل تحت الخط.
///
/// الصيغة (little endian): "RGN1"، عرض u16، ارتفاع u16، عدد u16، ثم أزواج
/// varint (رقم المنطقة، طول التكرار) بترتيب الصفوف.
class RegionMap {
  RegionMap._(this.width, this.height, this.count, this.ids, this.areas,
      this.background);

  final int width;
  final int height;
  final int count;
  final Uint16List ids;

  /// مساحة كل منطقة بالبكسل (بالفهرس = رقم المنطقة).
  final Int32List areas;

  /// الورقة حول الرسمة: أكبر منطقة تلمس الحافة. لا تُحسب في الإكمال.
  final int background;

  static RegionMap parse(Uint8List b) {
    if (b.length < 10 ||
        b[0] != 0x52 ||
        b[1] != 0x47 ||
        b[2] != 0x4E ||
        b[3] != 0x31) {
      throw const FormatException('not a region map');
    }
    final w = b[4] | (b[5] << 8), h = b[6] | (b[7] << 8);
    final n = b[8] | (b[9] << 8);
    if (w == 0 || h == 0 || n == 0) throw const FormatException('empty map');
    final ids = Uint16List(w * h);
    var p = 10, i = 0;
    int varint() {
      var v = 0, shift = 0;
      while (true) {
        if (p >= b.length || shift > 28) {
          throw const FormatException('truncated region map');
        }
        final x = b[p++];
        v |= (x & 0x7F) << shift;
        if (x < 0x80) return v;
        shift += 7;
      }
    }

    while (i < ids.length) {
      final id = varint(), len = varint();
      if (id < 1 || id > n || len < 1) {
        throw const FormatException('bad region run');
      }
      final end = min(i + len, ids.length);
      ids.fillRange(i, end, id);
      i = end;
    }
    final areas = Int32List(n + 1);
    for (final id in ids) {
      areas[id]++;
    }
    var bg = ids[0];
    void edge(int id) {
      if (areas[id] > areas[bg]) bg = id;
    }

    for (var x = 0; x < w; x++) {
      edge(ids[x]);
      edge(ids[(h - 1) * w + x]);
    }
    for (var y = 0; y < h; y++) {
      edge(ids[y * w]);
      edge(ids[y * w + w - 1]);
    }
    return RegionMap._(w, h, n, ids, areas, bg);
  }

  /// المنطقة تحت نقطة (نسبة 0–1 من العرض والارتفاع).
  int at(double fx, double fy) {
    final x = (fx * width).floor().clamp(0, width - 1);
    final y = (fy * height).floor().clamp(0, height - 1);
    return ids[y * width + x];
  }

  /// كم لُوِّن من الرسمة (بالمساحة، من غير الورقة حولها): 0–1.
  double completion(Map<int, int> fills) {
    var total = 0, colored = 0;
    for (var id = 1; id <= count; id++) {
      if (id == background) continue;
      total += areas[id];
      if (fills.containsKey(id)) colored += areas[id];
    }
    return total == 0 ? 0 : colored / total;
  }

  /// ألوان المناطق كبكسلات RGBA تُرسم تحت الخطوط. [stride] يصغّر للمعرض.
  Uint8List render(Map<int, int> fills, {int stride = 1}) {
    final w = width ~/ stride, h = height ~/ stride;
    final lut = Uint32List(count + 1)..fillRange(0, count + 1, _rgba(_paper));
    fills.forEach((id, c) {
      if (id >= 1 && id <= count && c >= 0 && c < coloringPalette.length) {
        lut[id] = _rgba(coloringPalette[c]);
      }
    });
    final out = Uint32List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * stride * width, o = y * w;
      for (var x = 0; x < w; x++) {
        out[o + x] = lut[ids[row + x * stride]];
      }
    }
    return out.buffer.asUint8List();
  }

  /// لون ARGB إلى كلمة تُقرأ بايتاتها R,G,B,A بترتيب ذاكرة الجهاز.
  static int _rgba(int argb) {
    final a = (argb >> 24) & 0xFF, r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF, b = argb & 0xFF;
    return Endian.host == Endian.little
        ? (a << 24) | (b << 16) | (g << 8) | r
        : (r << 24) | (g << 16) | (b << 8) | a;
  }
}

/// تلوين صفحة واحدة: لون كل منطقة (رقمه في العلبة)، وهل اكتملت مرة.
class PageFills {
  const PageFills({this.fills = const {}, this.done = false});

  final Map<int, int> fills;
  final bool done;

  PageFills paint(int region, int color) {
    final next = {...fills};
    if (color == coloringEraser) {
      next.remove(region);
    } else {
      next[region] = color;
    }
    return PageFills(fills: next, done: done);
  }

  PageFills copyWith({Map<int, int>? fills, bool? done}) =>
      PageFills(fills: fills ?? this.fills, done: done ?? this.done);
}

/// كتاب التلوين للطفل: كل صفحاته الملوّنة. يُحفظ على الجهاز فقط.
class ColoringBook {
  const ColoringBook([this.pages = const {}]);

  final Map<String, PageFills> pages;

  static String key(int childId) => 'coloring_$childId';

  PageFills page(String id) => pages[id] ?? const PageFills();

  ColoringBook withPage(String id, PageFills p) =>
      ColoringBook({...pages, id: p});

  String encode() => jsonEncode({
        'v': 1,
        'pages': {
          for (final e in pages.entries)
            e.key: {
              'f': {
                for (final f in e.value.fills.entries) '${f.key}': f.value,
              },
              if (e.value.done) 'done': true,
            },
        },
      });

  /// يتجاهل أي بيانات تالفة أو صفحة لم تعد في الكتاب.
  static ColoringBook decode(String? raw) {
    if (raw == null || raw.isEmpty) return const ColoringBook();
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return const ColoringBook();
    }
    final pages = j is Map ? j['pages'] : null;
    if (pages is! Map) return const ColoringBook();
    final out = <String, PageFills>{};
    for (final e in pages.entries) {
      final id = e.key, v = e.value;
      if (id is! String || coloringPageById(id) == null || v is! Map) continue;
      final f = v['f'];
      final fills = <int, int>{};
      if (f is Map) {
        for (final x in f.entries) {
          final region = int.tryParse('${x.key}');
          final c = x.value;
          if (region == null || region < 1 || c is! int) continue;
          if (c < 0 || c >= coloringPalette.length || c == coloringEraser) {
            continue;
          }
          fills[region] = c;
        }
      }
      out[id] = PageFills(fills: fills, done: v['done'] == true);
    }
    return ColoringBook(out);
  }
}
