import 'age_band.dart';
import 'whole_days.dart';

/// جدول المراجعة المتباعدة (صناديق ليتنر): بعد كل مراجعة ناجحة تتباعد المرة التالية.
const reviewIntervalsDays = [1, 3, 7, 14, 30];

int get maxReviewBox => reviewIntervalsDays.length - 1;

/// الصندوق بعد مراجعة: النجاح يرفعه (حتى الأخير)، والنسيان يعيده إلى الأول.
int nextBox(int box, {required bool remembered}) =>
    remembered ? (box + 1 > maxReviewBox ? maxReviewBox : box + 1) : 0;

/// تاريخ الاستحقاق التالي لصندوق معيّن، بدءًا من [today] (يُهمل وقت اليوم).
DateTime dueDateFor(int box, DateTime today) =>
    DateTime(today.year, today.month, today.day + reviewIntervalsDays[box]);

/// كم درسًا يُراجَع في اليوم: قليل يتسع له وقت الطفل مع حصته، ولو تراكم أكثر منه.
int dailyReviews(AgeBand band) => switch (band) {
      AgeBand.buraem => 2,
      AgeBand.atfal => 3,
      AgeBand.nashia => 4,
      AgeBand.murahiqun => 5,
    };

/// درس في جدول المراجعة: صندوقه، وموعده، ومتى تعلّمه الطفل (null: قبل أن نحفظ
/// التاريخ)، وسورته إن كان درس حفظ.
typedef ReviewEntry = ({
  String id,
  int box,
  DateTime due,
  DateTime? learned,
  int? surah,
});

/// ما بقي من مراجعة اليوم: أقرب ما استحق إلى النسيان (تأخُّره قياسًا إلى مدة صندوقه)،
/// حتى يبلغ ما راجعه اليوم [limit]. والباقي للأيام التالية. والسورة لا تتكرر في
/// اليوم، مهما تعدّدت دروسها.
List<String> reviewsLeft(Iterable<ReviewEntry> all, DateTime now, int limit) {
  final waiting = <(double, int, ReviewEntry)>[];
  final seen = <Object>{}; // ما راجعه اليوم، ثم ما اخترناه له
  for (final e in all) {
    final late = daysBetween(e.due, now);
    final every = reviewIntervalsDays[e.box];
    if (late >= 0) {
      waiting.add(((late + 1) / every, waiting.length, e));
    } else if (late == -every &&
        (e.box > 0 || e.learned == null || daysBetween(e.learned!, now) > 0)) {
      // موعده بعد مدة صندوقه كاملة، ولم يتعلّمه اليوم: راجعه اليوم.
      seen.add(e.surah ?? e.id);
    }
  }
  waiting.sort((a, b) {
    final nearer = b.$1.compareTo(a.$1);
    return nearer != 0 ? nearer : a.$2.compareTo(b.$2);
  });
  return [
    for (final (_, _, e) in waiting)
      if (seen.length < limit && seen.add(e.surah ?? e.id)) e.id
  ];
}
