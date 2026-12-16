/// كلمات الآية كما يعرضها التطبيق، لتلوين كلمات المثال في دروس التجويد.
///
/// النص يأتي من المصدر بالمرجع (لا يُكتب نص قرآني يدويًا)، ويُقسم على المسافات.
/// علامات الوقف (ۖ ۗ ۚ …) ورمز الحزب ورمز السجدة تأتي مفصولة بمسافة، وليست
/// كلمات: لا تُعدّ في أرقام الكلمات الملوّنة. [word] رقم الكلمة من 0، و null
/// للعلامة. (أداة tool/tajweed_check.py تعدّ الكلمات بالطريقة نفسها.)
List<({String text, int? word})> ayahTokens(String ayah) {
  final out = <({String text, int? word})>[];
  var n = 0;
  for (final t in ayah.trim().split(RegExp(r'\s+'))) {
    if (t.isEmpty) continue;
    out.add((text: t, word: isAyahWord(t) ? n++ : null));
  }
  return out;
}

/// فيها حرف عربي (لا علامة وقف أو رمز فقط).
bool isAyahWord(String token) => token.runes
    .any((r) => (r >= 0x0621 && r <= 0x064A) || (r >= 0x0671 && r <= 0x06D3));

/// عدد كلمات الآية (بلا علامات الوقف).
int ayahWordCount(String ayah) =>
    ayahTokens(ayah).where((t) => t.word != null).length;
