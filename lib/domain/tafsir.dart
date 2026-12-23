import 'dart:convert';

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
