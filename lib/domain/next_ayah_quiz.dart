import 'dart:math';

/// سؤال «أكمل الآية»: تُعرض آية، ويختار الطفل الآية التي تليها.
/// النصوص كلها من نص السورة الموثّق نفسه، فلا يُكتب أي نص قرآني يدويًا.
class NextAyahQuestion {
  const NextAyahQuestion({
    required this.prompt,
    required this.promptNumber,
    required this.options,
    required this.answer,
  });

  /// نص الآية المعروضة.
  final String prompt;

  /// رقمها في السورة.
  final int promptNumber;

  /// ثلاثة اختيارات (أو أقل إن كانت السورة قصيرة جدًا).
  final List<String> options;

  /// موضع الإجابة الصحيحة في [options].
  final int answer;
}

/// نسبة النجاح التي تُعدّ «تذكّرَ» السورة في جدول المراجعة.
const nextAyahPassRatio = 0.8;

/// يبني حتى [maxQuestions] سؤالًا من آيات سورة بالترتيب.
/// لكل آية (عدا الأخيرة): الصحيحة هي التالية، والمشتِّتات آيات أخرى
/// من السورة نفسها ليست المعروضة ولا التالية، وبنص مختلف.
List<NextAyahQuestion> buildNextAyahQuiz(
  List<String> ayahs, {
  int maxQuestions = 5,
  int? seed,
}) {
  if (ayahs.length < 3) return const [];
  final rnd = Random(seed);
  final starts = List<int>.generate(ayahs.length - 1, (i) => i)..shuffle(rnd);
  final picked = starts.take(maxQuestions).toList()..sort();
  final out = <NextAyahQuestion>[];
  for (final i in picked) {
    final correct = ayahs[i + 1];
    final pool = <String>{
      for (var j = 0; j < ayahs.length; j++)
        if (j != i && j != i + 1 && ayahs[j] != correct && ayahs[j] != ayahs[i])
          ayahs[j],
    }.toList()
      ..shuffle(rnd);
    if (pool.isEmpty) continue;
    final options = [correct, ...pool.take(2)]..shuffle(rnd);
    out.add(NextAyahQuestion(
      prompt: ayahs[i],
      promptNumber: i + 1,
      options: options,
      answer: options.indexOf(correct),
    ));
  }
  return out;
}

/// هل النتيجة كافية لاعتبار السورة محفوظة في هذه المراجعة؟
bool nextAyahPassed(int correct, int total) =>
    total > 0 && correct / total >= nextAyahPassRatio;
