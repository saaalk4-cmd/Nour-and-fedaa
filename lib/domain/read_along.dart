/// القراءة مع الصوت: توقيت كل كلمة في المقطع لتلوين الكلمة التي تُنطق الآن.
library;

/// كلمات النص كما يقرؤها الصوت: كل ما بين المسافات كلمة.
List<String> readAlongWords(String text) => text.trim().split(RegExp(r'\s+'));

/// الكلمة التي تُنطق عند [ms] من بداية المقطع (-1 قبل أول كلمة).
int wordAt(List<int> marks, int ms) {
  var i = -1;
  while (i + 1 < marks.length && marks[i + 1] <= ms) {
    i++;
  }
  return i;
}

/// توقيت بداية كل كلمة منطوقة في [audio] (بالمللي ثانية)، بعدد من [counts]
/// (عدد الكلمات المقبول لما قد يُنطق). يرفض توقيتًا بلا صوت أو بعدد آخر أو غير مرتّب.
List<int>? parseMarks(Object? raw,
    {required String? audio, required Set<int> counts}) {
  if (raw == null) return null;
  final marks = [for (final m in raw as List<dynamic>) m as int];
  if (audio == null || counts.isEmpty) {
    throw const FormatException('توقيت كلمات بلا صوت أو بلا نص');
  }
  if (!counts.contains(marks.length)) {
    throw const FormatException('عدد التوقيتات لا يطابق كلمات النص');
  }
  for (var i = 1; i < marks.length; i++) {
    if (marks[i] < marks[i - 1]) {
      throw const FormatException('توقيت الكلمات غير مرتّب');
    }
  }
  return marks;
}
