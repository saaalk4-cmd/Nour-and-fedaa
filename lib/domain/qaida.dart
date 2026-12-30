import 'dart:convert';
import 'dart:math';

/// مسار «القاعدة» (5–7 سنوات): من شكل الحرف إلى الحركة إلى قراءة الكلمة،
/// على طريقة الصوتيات التركيبية: لا ينتقل الطفل لمرحلة قبل أن يتقن ما قبلها.
/// محتوى تعليمي لغوي بحت، بلا نص ديني.

const arabicLetters = [
  'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', //
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
];

/// حروف لا تتصل بما بعدها: ليس لها شكل أول ووسط مختلف.
const nonConnectors = {'ا', 'د', 'ذ', 'ر', 'ز', 'و'};

/// حروف متشابهة الرسم تختلف في النقاط: أنفع مشتِّت للتعلّم.
const _lookAlikes = [
  ['ب', 'ت', 'ث', 'ن', 'ي'],
  ['ج', 'ح', 'خ'],
  ['د', 'ذ'],
  ['ر', 'ز'],
  ['س', 'ش'],
  ['ص', 'ض'],
  ['ط', 'ظ'],
  ['ع', 'غ'],
  ['ف', 'ق'],
];

enum LetterPosition { start, middle, end }

const _tatweel = 'ـ';

/// شكل الحرف في موضعه من الكلمة (بالتطويل لإظهار الاتصال).
String letterForm(String letter, LetterPosition p) => switch (p) {
      LetterPosition.start => '$letter$_tatweel',
      LetterPosition.middle => '$_tatweel$letter$_tatweel',
      LetterPosition.end => '$_tatweel$letter',
    };

String positionLabel(LetterPosition p) => switch (p) {
      LetterPosition.start => 'في أول الكلمة',
      LetterPosition.middle => 'في وسط الكلمة',
      LetterPosition.end => 'في آخر الكلمة',
    };

enum Haraka {
  fatha('َ', 'فتحة'),
  damma('ُ', 'ضمة'),
  kasra('ِ', 'كسرة'),
  sukun('ْ', 'سكون');

  const Haraka(this.mark, this.label);
  final String mark;
  final String label;
}

/// كلمات ثلاثية مشكولة لتمرين التركيب: كل حرف بحركته.
const blendWords = [
  ['كَ', 'تَ', 'بَ'],
  ['ذَ', 'هَ', 'بَ'],
  ['جَ', 'لَ', 'سَ'],
  ['شَ', 'رِ', 'بَ'],
  ['لَ', 'عِ', 'بَ'],
  ['رَ', 'سَ', 'مَ'],
  ['فَ', 'تَ', 'حَ'],
  ['سَ', 'مِ', 'عَ'],
  ['حَ', 'مَ', 'لَ'],
  ['نَ', 'ظَ', 'رَ'],
  ['قَ', 'رَ', 'أَ'],
  ['زَ', 'رَ', 'عَ'],
  ['خَ', 'رَ', 'جَ'],
  ['دَ', 'خَ', 'لَ'],
  ['صَ', 'عِ', 'دَ'],
  ['وَ', 'صَ', 'لَ'],
];

/// مراحل المسار بالترتيب.
enum QaidaStage {
  forms('أشكال الحرف', 'ـبـ'),
  harakat('الحركات', 'بَ'),
  blend('أركّب الكلمة', '🧩');

  const QaidaStage(this.title, this.icon);
  final String title;
  final String icon;
}

/// نسبة الإتقان المطلوبة لفتح المرحلة التالية.
const qaidaMastery = 0.8;

/// أسئلة الجولة، والإجابات الصحيحة التي تفتح المرحلة التالية. بهما نكلّم الطفل:
/// من يتعلّم حروفه لا يعرف النسبة المئوية.
const qaidaRound = 8;
final qaidaNeeded = (qaidaMastery * qaidaRound).ceil();

/// سؤال اختيار من متعدد.
class QaidaQuestion {
  const QaidaQuestion({
    required this.instruction,
    required this.prompt,
    required this.options,
    required this.answer,
  });

  /// التعليمة («كيف يُكتب في أول الكلمة؟»).
  final String instruction;

  /// ما يُعرض كبيرًا (الحرف، أو المقطع، أو أجزاء الكلمة).
  final String prompt;
  final List<String> options;
  final int answer;
}

List<T> _pickOthers<T>(List<T> pool, T not, int n, Random r) =>
    (pool.where((x) => x != not).toList()..shuffle(r)).take(n).toList();

QaidaQuestion _mc(String instruction, String prompt, String correct,
    List<String> wrong, Random r) {
  final opts = [correct, ...wrong]..shuffle(r);
  return QaidaQuestion(
    instruction: instruction,
    prompt: prompt,
    options: opts,
    answer: opts.indexOf(correct),
  );
}

/// مشتِّتان: واحد شبيه في الرسم إن وُجد، والآخر من بقية الحروف.
List<String> _distractors(String letter, List<String> allowed, Random r) {
  final group =
      _lookAlikes.firstWhere((g) => g.contains(letter), orElse: () => const []);
  final similar = group
      .where((x) => x != letter && allowed.contains(x))
      .toList()
    ..shuffle(r);
  final out = <String>[if (similar.isNotEmpty) similar.first];
  for (final x in _pickOthers(allowed, letter, allowed.length, r)) {
    if (out.length == 2) break;
    if (!out.contains(x)) out.add(x);
  }
  return out;
}

List<QaidaQuestion> _forms(int n, Random r) {
  final connectors =
      arabicLetters.where((l) => !nonConnectors.contains(l)).toList();
  final out = <QaidaQuestion>[];
  for (var i = 0; i < n; i++) {
    // ثلثا الأسئلة: «كيف يُكتب في موضع كذا؟»، والثلث: «أين هذا الشكل؟».
    if (i % 3 == 2) {
      final l = connectors[r.nextInt(connectors.length)];
      final p = LetterPosition.values[r.nextInt(3)];
      final opts = LetterPosition.values.map(positionLabel).toList();
      out.add(QaidaQuestion(
        instruction: 'أين يقع هذا الشكل من الكلمة؟',
        prompt: letterForm(l, p),
        options: opts,
        answer: p.index,
      ));
      continue;
    }
    final p = LetterPosition.values[r.nextInt(3)];
    // الحروف غير المتصلة لا تأتي إلا في آخر الكلمة بشكل مختلف.
    final pool = p == LetterPosition.end ? arabicLetters : connectors;
    final l = pool[r.nextInt(pool.length)];
    out.add(_mc(
      'كيف يُكتب «$l» ${positionLabel(p)}؟',
      l,
      letterForm(l, p),
      [for (final d in _distractors(l, pool, r)) letterForm(d, p)],
      r,
    ));
  }
  return out;
}

List<QaidaQuestion> _harakat(int n, Random r) {
  final letters = arabicLetters.where((l) => l != 'ا').toList();
  final out = <QaidaQuestion>[];
  for (var i = 0; i < n; i++) {
    final l = letters[r.nextInt(letters.length)];
    final h = Haraka.values[r.nextInt(Haraka.values.length)];
    if (i.isEven) {
      // اسم الحركة من شكلها.
      out.add(_mc(
        'ما حركة هذا الحرف؟',
        '$l${h.mark}',
        h.label,
        [for (final x in _pickOthers(Haraka.values, h, 2, r)) x.label],
        r,
      ));
    } else {
      // الحرف نفسه بحركة مسمّاة.
      out.add(_mc(
        'أين «$l» عليه ${h.label}؟',
        l,
        '$l${h.mark}',
        [for (final x in _pickOthers(Haraka.values, h, 2, r)) '$l${x.mark}'],
        r,
      ));
    }
  }
  return out;
}

List<QaidaQuestion> _blend(int n, Random r) {
  final words = [...blendWords]..shuffle(r);
  final out = <QaidaQuestion>[];
  for (var i = 0; i < n; i++) {
    final w = words[i % words.length];
    final correct = w.join();
    // مشتِّتات: الحروف نفسها بترتيب آخر.
    final perms = <String>{
      for (final p in const [
        [1, 0, 2],
        [2, 1, 0],
        [0, 2, 1],
        [2, 0, 1],
        [1, 2, 0],
      ])
        [for (final k in p) w[k]].join(),
    }..remove(correct);
    final wrong = (perms.toList()..shuffle(r)).take(2).toList();
    out.add(
        _mc('ركّب الحروف: أيّ كلمة هذه؟', w.join('  +  '), correct, wrong, r));
  }
  return out;
}

/// جولة من [n] أسئلة للمرحلة.
List<QaidaQuestion> buildQaidaRound(QaidaStage s,
    {int n = qaidaRound, int? seed}) {
  final r = Random(seed);
  return switch (s) {
    QaidaStage.forms => _forms(n, r),
    QaidaStage.harakat => _harakat(n, r),
    QaidaStage.blend => _blend(n, r),
  };
}

/// أفضل نتيجة لكل مرحلة (0–1)، محفوظة على الجهاز.
class QaidaProgress {
  const QaidaProgress(this.best);

  final Map<QaidaStage, double> best;

  double bestOf(QaidaStage s) => best[s] ?? 0;
  bool mastered(QaidaStage s) => bestOf(s) >= qaidaMastery;

  /// المرحلة مفتوحة إن كانت الأولى أو أُتقنت التي قبلها.
  bool unlocked(QaidaStage s) =>
      s.index == 0 || mastered(QaidaStage.values[s.index - 1]);

  QaidaProgress record(QaidaStage s, int correct, int total) {
    if (total <= 0) return this;
    final score = correct / total;
    if (score <= bestOf(s)) return this;
    return QaidaProgress({...best, s: score});
  }

  String encode() =>
      jsonEncode({for (final e in best.entries) e.key.name: e.value});

  static QaidaProgress decode(String? raw) {
    if (raw == null) return const QaidaProgress({});
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return QaidaProgress({
        for (final s in QaidaStage.values)
          if (j[s.name] is num) s: (j[s.name] as num).toDouble().clamp(0, 1),
      });
    } catch (_) {
      return const QaidaProgress({});
    }
  }
}
