import 'course_session.dart';
import 'friday.dart';

/// شارة: مكافأة لطيفة بلا مقارنة بين الأطفال.
class BadgeDef {
  const BadgeDef(this.id, this.emoji, this.title, this.earnedBy);

  final String id;
  final String emoji;
  final String title;

  /// هل استحقها الطفل بهذه الإحصاءات؟
  final bool Function(BadgeStats) earnedBy;
}

class BadgeStats {
  const BadgeStats({
    required this.lessonsDone,
    required this.stars,
    this.sessionsDone = 0,
    this.unitsDone = 0,
    this.courseTotal = 0,
    this.fridayLessons = 0,
  });

  final int lessonsDone;
  final int stars;

  /// حصص منهج السنة المكتملة، والوحدات المكتملة، وعدد حصص المنهج كله.
  final int sessionsDone;
  final int unitsDone;
  final int courseTotal;

  /// دروس أُتمّت اليوم إن كان اليوم جمعة (وإلا ٠).
  final int fridayLessons;
}

/// إحصاءات منهج السنة من حصصه وما أتمّه الطفل.
({int sessions, int units}) courseStats(
    List<CourseSession> all, Set<String> done) {
  final byUnit = <int, bool>{};
  var sessions = 0;
  for (final s in all) {
    final d = s.isDone(done);
    if (d) sessions++;
    byUnit[s.unit] = (byUnit[s.unit] ?? true) && d;
  }
  return (sessions: sessions, units: byUnit.values.where((v) => v).length);
}

final badgeDefs = <BadgeDef>[
  BadgeDef('first_lesson', '🌱', 'أول درس', (s) => s.lessonsDone >= 1),
  BadgeDef('five_lessons', '🌿', 'خمسة دروس', (s) => s.lessonsDone >= 5),
  BadgeDef('ten_stars', '⭐', 'عشر نجوم', (s) => s.stars >= 10),
  BadgeDef('first_session', '🗓️', 'أول حصة', (s) => s.sessionsDone >= 1),
  BadgeDef('first_unit', '🏅', 'أول وحدة', (s) => s.unitsDone >= 1),
  BadgeDef('friday_star', '🕌', 'نجم الجمعة',
      (s) => s.fridayLessons >= FridayChallenge.goal),
  BadgeDef('half_course', '🌙', 'نصف المنهج',
      (s) => s.courseTotal > 0 && s.sessionsDone * 2 >= s.courseTotal),
  BadgeDef('full_course', '🏆', 'أتممت السنة',
      (s) => s.courseTotal > 0 && s.sessionsDone >= s.courseTotal),
];

BadgeDef? badgeById(String id) {
  for (final b in badgeDefs) {
    if (b.id == id) return b;
  }
  return null;
}
