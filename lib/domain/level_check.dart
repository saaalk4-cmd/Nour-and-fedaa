import 'dart:math';

import 'age_band.dart';
import 'lesson.dart';

const kMaxStartLevel = 3;

/// سؤال في «اختبار المستوى»: خطوة اختيار من درس في التطبيق، بنصه وصوته
/// ومراجعته كما هي. لا يُكتب للاختبار سؤال من عندنا.
class LevelQuestion {
  LevelQuestion(this.lesson, this.index);

  final Lesson lesson;

  /// ترتيب الخطوة في الدرس (من 0).
  final int index;

  late final LessonStep step = lesson.steps[index];
  late final String track = lesson.placementTrack!;
  int get level => lesson.level;
}

/// اختبار فئة: أسئلة قليلة، ثم سور قسم «قرآني» ليختار الطفل ما يحفظه منها.
class LevelCheck {
  const LevelCheck({
    required this.band,
    required this.questions,
    required this.surahs,
  });

  final AgeBand band;

  /// بترتيب عرضها، والمسار الواحد من الأسهل إلى الأصعب.
  final List<LevelQuestion> questions;

  /// دروس السور بترتيبها.
  final List<Lesson> surahs;

  /// السؤال الذي بعد [answers] (فهرس السؤال ← فهرس الخيار، و null = «لا أعرف»)،
  /// أو null إن لم يبقَ ما يُسأل عنه.
  int? next(Map<int, int?> answers) => _open(answers).firstOrNull;

  /// كم سؤالًا قد يُسأل بعد [answers].
  int left(Map<int, int?> answers) => _open(answers).length;

  /// ما لم يُسأل بعد. أول خطأ أو «لا أعرف» يوقف مساره: عُرف من أين يبدأ الطفل
  /// فيه، فلا نتعبه بأصعب.
  Iterable<int> _open(Map<int, int?> answers) {
    final done = {
      for (final i in answers.keys)
        if (!_right(answers, i)) questions[i].track
    };
    return Iterable<int>.generate(questions.length).where(
        (i) => !answers.containsKey(i) && !done.contains(questions[i].track));
  }

  bool _right(Map<int, int?> answers, int i) =>
      answers[i] == questions[i].step.answer;

  /// من أين يبدأ الطفل: كل مستوى أجاب أسئلته كلها يتخطّاه، وفي القرآن يبدأ من
  /// أول سورة ليست في [known]. لا يُعرض على الطفل أي «درجة».
  Placement placement(Map<int, int?> answers, Set<int> known) {
    final levels = <String, int>{};
    for (final track in {for (final q in questions) q.track}) {
      final mine = [
        for (var i = 0; i < questions.length; i++)
          if (questions[i].track == track) i
      ];
      final missed = [
        for (final i in mine)
          if (!_right(answers, i)) questions[i].level
      ];
      levels[track] = min(kMaxStartLevel,
          missed.isEmpty ? questions[mine.last].level + 1 : missed.reduce(min));
    }
    if (surahs.isNotEmpty) {
      levels['quran'] = surahs
          .firstWhere((l) => !known.containsAll(l.surahs),
              orElse: () => surahs.last)
          .level;
    }
    return Placement(band: band, levels: levels, surahs: known);
  }
}

/// نتيجة اختبار المستوى: من أين يبدأ الطفل في كل مسار، والسور التي يحفظها.
class Placement {
  const Placement({this.band, this.levels = const {}, this.surahs = const {}});

  /// الفئة التي أُجري لها الاختبار (null = نتيجة قديمة لم تُحفظ فئتها).
  final AgeBand? band;

  /// المسار ← مستوى البداية فيه.
  final Map<String, int> levels;

  /// أرقام السور التي قال الطفل إنه يحفظها.
  final Set<int> surahs;

  bool get isEmpty => levels.isEmpty && surahs.isEmpty;

  /// هل تصلح مستوياته لفئة [child]؟ المستوى 3 عند «الأطفال» حركات الحروف، وعند
  /// «الناشئة» أزمنة الفعل، فمن كبر يبدأ فئته من أولها حتى يعيد الاختبار.
  bool fits(AgeBand child) => band == null || band == child;

  /// مستوى البداية في [track] لطفل في فئة [child]؛ ما لا نتيجة له يبدأ من 1.
  int start(String? track, AgeBand child) =>
      fits(child) ? levels[track] ?? 1 : 1;
}
