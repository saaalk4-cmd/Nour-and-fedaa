/// تحدّي الجمعة: في يوم الجمعة يصير تحدّي اليوم ثلاثة دروس، ومن أتمّها نال
/// شارة «نجم الجمعة».
class FridayChallenge {
  static const goal = 3;

  /// الساعة (تُستبدل في الاختبارات).
  static DateTime Function() now = DateTime.now;

  static bool isFriday([DateTime? d]) =>
      (d ?? now()).weekday == DateTime.friday;
}
