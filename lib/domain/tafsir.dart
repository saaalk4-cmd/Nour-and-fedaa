import 'dart:convert';

/// معنى آية بعينها، وأول آية وآخر آية يشرحهما نصه معًا، ومصدره.
typedef AyahTafsir = ({int first, int last, String text, String source});

/// معاني آيات سورة من «التفسير الميسّر» كما نُسخت من مصدرها حرفيًا.
class SurahMeanings {
  const SurahMeanings({
    required this.surah,
    required this.source,
    required this.meanings,
  });

  final int surah;
  final String source;

  /// معنى كل آية بترتيبها (الأولى = الآية 1).
  final List<String> meanings;

  String? of(int ayah) =>
      ayah >= 1 && ayah <= meanings.length ? meanings[ayah - 1] : null;

  /// أول آية وآخر آية يشرحها معنى [ayah]: التفسير الميسّر يشرح آيات متتالية
  /// معًا أحيانًا، فيتكرر النص نفسه لكل منها كما في المصدر.
  (int, int) groupOf(int ayah) {
    final text = of(ayah);
    if (text == null) return (ayah, ayah);
    var first = ayah, last = ayah;
    while (first > 1 && meanings[first - 2] == text) {
      first--;
    }
    while (last < meanings.length && meanings[last] == text) {
      last++;
    }
    return (first, last);
  }

  AyahTafsir? tafsirOf(int ayah) {
    final text = of(ayah);
    if (text == null) return null;
    final (first, last) = groupOf(ayah);
    return (first: first, last: last, text: text, source: source);
  }

  factory SurahMeanings.fromJson(Map<String, dynamic> j) {
    final m = (j['meanings'] as List<dynamic>? ?? const []).cast<String>();
    final source = j['source'] as String?;
    if (m.isEmpty || m.any((s) => s.trim().isEmpty)) {
      throw const FormatException('معانٍ ناقصة');
    }
    if (source == null || source.isEmpty) {
      throw const FormatException('المعاني بلا مصدر');
    }
    return SurahMeanings(surah: j['surah'] as int, source: source, meanings: m);
  }

  factory SurahMeanings.fromJsonString(String s) =>
      SurahMeanings.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

/// معاني آيات مفردة من سور ليست للحفظ، فلا تدخل معانيها كلها التطبيق (دروس
/// «أسماء الله الحسنى»)، وكل معنى بالآيات التي يشرحها معًا.
class VerseMeanings {
  const VerseMeanings({required this.source, required this.meanings});

  final String source;
  final List<({int surah, int first, int last, String text})> meanings;

  AyahTafsir? of(int surah, int ayah) {
    for (final m in meanings) {
      if (m.surah == surah && m.first <= ayah && ayah <= m.last) {
        return (first: m.first, last: m.last, text: m.text, source: source);
      }
    }
    return null;
  }

  factory VerseMeanings.fromJson(Map<String, dynamic> j) {
    final source = j['source'] as String?;
    if (source == null || source.isEmpty) {
      throw const FormatException('المعاني بلا مصدر');
    }
    final meanings = [
      for (final m in (j['meanings'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>())
        (
          surah: m['surah'] as int,
          first: m['first'] as int,
          last: m['last'] as int,
          text: m['text'] as String,
        )
    ];
    if (meanings.isEmpty ||
        meanings.any((m) => m.text.trim().isEmpty || m.last < m.first)) {
      throw const FormatException('معانٍ ناقصة');
    }
    return VerseMeanings(source: source, meanings: meanings);
  }

  factory VerseMeanings.fromJsonString(String s) =>
      VerseMeanings.fromJson(jsonDecode(s) as Map<String, dynamic>);
}
