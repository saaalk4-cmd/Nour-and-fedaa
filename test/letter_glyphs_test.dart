import 'package:buraq/domain/qaida.dart';
import 'package:buraq/features/trace/trace_screens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// عدد أجزاء كل حرف: الجسم ونقاطه (والكاف بعلامتها الداخلية).
const _parts = {
  'ا': 1, 'ب': 2, 'ت': 3, 'ث': 4, 'ج': 2, 'ح': 1, 'خ': 2, 'د': 1, //
  'ذ': 2, 'ر': 1, 'ز': 2, 'س': 1, 'ش': 4, 'ص': 1, 'ض': 2, 'ط': 1,
  'ظ': 2, 'ع': 1, 'غ': 2, 'ف': 2, 'ق': 3, 'ك': 2, 'ل': 1, 'م': 1,
  'ن': 2, 'ه': 1, 'و': 1, 'ي': 3,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // بخط التطبيق الحقيقي: الرسم يُقرأ من الخط نفسه، فيلزم أن تظهر كل النقاط.
  test('every letter is read from the real font with all its dots', () async {
    final loader = FontLoader('Baloo')
      ..addFont(rootBundle.load('assets/fonts/BalooBhaijaan2-800.ttf'));
    await loader.load();
    expect(_parts.keys.toList(), arabicLetters);
    for (final l in arabicLetters) {
      final g = (await GlyphShape.build(l)).grid;
      expect(g.parts.length, _parts[l], reason: l);
      // الحرف يملأ اللوحة بحجم مريح للإصبع، لا ضئيلًا ولا طاغيًا.
      expect(g.total / (g.n * g.n), inInclusiveRange(0.08, 0.4), reason: l);
    }
  });
}
