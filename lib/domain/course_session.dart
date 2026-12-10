import 'dart:convert';

/// حصة في منهج السنة: درسان (أو أكثر) يُؤخذان معًا، ضمن وحدة.
class CourseSession {
  const CourseSession({
    required this.n,
    required this.unit,
    required this.unitTitle,
    required this.lessons,
  });

  final int n;
  final int unit;
  final String unitTitle;
  final List<String> lessons;

  bool isDone(Set<String> done) => lessons.every(done.contains);

  /// الحصة من غير الدروس الموقوفة مؤقتًا. الحصة اللي اتوقفت دروسها كلها
  /// تفضل برقمها (فاضية)، فتُعدّ مكتملة ولا يقف الطفل عندها.
  CourseSession without(Set<String> paused) =>
      paused.isEmpty || !lessons.any(paused.contains)
          ? this
          : CourseSession(
              n: n,
              unit: unit,
              unitTitle: unitTitle,
              lessons: [
                for (final l in lessons)
                  if (!paused.contains(l)) l
              ],
            );

  factory CourseSession.fromJson(Map<String, dynamic> j) {
    final lessons = (j['lessons'] as List<dynamic>).cast<String>();
    if (lessons.isEmpty) throw const FormatException('حصة بلا دروس');
    return CourseSession(
      n: j['n'] as int,
      unit: j['unit'] as int,
      unitTitle: j['unit_title'] as String,
      lessons: lessons,
    );
  }

  /// يقرأ ملف منهج الفئة ويتحقق أن الحصص مرقّمة 1، 2، 3… بلا فجوات.
  static List<CourseSession> listFromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    final list = [
      for (final e in j['sessions'] as List<dynamic>)
        CourseSession.fromJson(e as Map<String, dynamic>)
    ];
    for (var i = 0; i < list.length; i++) {
      if (list[i].n != i + 1) {
        throw FormatException('ترقيم الحصص غير متصل عند ${list[i].n}');
      }
    }
    return list;
  }
}

/// حصة اليوم: أول حصة لم تكتمل دروسها، أو الأخيرة إن اكتمل المنهج.
CourseSession? pickTodaySession(List<CourseSession> all, Set<String> done) {
  if (all.isEmpty) return null;
  for (final s in all) {
    if (!s.isDone(done)) return s;
  }
  return all.last;
}

/// تقدّم الطفل في منهج السنة: عدد الحصص المكتملة، والحصة الحالية.
({int completed, int total, CourseSession? current}) courseProgress(
    List<CourseSession> all, Set<String> done) {
  final completed = all.where((s) => s.isDone(done)).length;
  return (
    completed: completed,
    total: all.length,
    current: pickTodaySession(all, done),
  );
}

/// حالة الحصة في خريطة المنهج.
enum SessionState { done, current, locked }

SessionState sessionState(
    CourseSession s, CourseSession? current, Set<String> done) {
  if (s.isDone(done)) return SessionState.done;
  if (current != null && s.n == current.n) return SessionState.current;
  // حصة بدأ الطفل أحد دروسها تُفتح أيضًا، فلا يُحبس عن درس بدأه.
  if (s.lessons.any(done.contains)) return SessionState.current;
  return SessionState.locked;
}
