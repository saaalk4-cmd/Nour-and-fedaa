import 'course_session.dart';

/// تحدّي الأسرة الأسبوعي: هدف واحد مشترك لكل الإخوة، بلا ترتيب بينهم.
/// العمل الجماعي يبني الانتماء، والمقارنة بين الإخوة تهدمه، فلا نعرض نصيب كل طفل.
const sessionsPerChildPerWeek = 2;

/// أول الأسبوع: السبت (الأسبوع الدراسي في أغلب البلاد العربية).
DateTime weekStart(DateTime now) {
  final d = DateTime(now.year, now.month, now.day);
  final back = (d.weekday - DateTime.saturday) % 7;
  return DateTime(d.year, d.month, d.day - back);
}

/// حصص المنهج التي اكتمل آخر دروسها منذ [since].
int sessionsFinishedSince(
  List<CourseSession> course,
  Map<String, DateTime> completedAt,
  DateTime since,
) {
  var n = 0;
  for (final s in course) {
    DateTime? last;
    var all = true;
    for (final l in s.lessons) {
      final t = completedAt[l];
      if (t == null) {
        all = false;
        break;
      }
      if (last == null || t.isAfter(last)) last = t;
    }
    if (all && !last!.isBefore(since)) n++;
  }
  return n;
}

class FamilyChallenge {
  const FamilyChallenge(
      {required this.done, required this.goal, required this.kids});

  final int done;
  final int goal;
  final int kids;

  bool get reached => done >= goal;
  double get fraction => goal == 0 ? 0 : (done / goal).clamp(0, 1).toDouble();
}
