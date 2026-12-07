/// أيام متتالية فيها درس مكتمل، تنتهي اليوم أو أمس
/// (لو لم يُكمل درسًا اليوم بعدُ، لا تنقطع السلسلة حتى نهاية اليوم).
///
/// يوم سماح: يوم غياب واحد بين يومين فيهما دروس لا يقطع السلسلة،
/// مرة واحدة في كل 7 أيام من السلسلة. يوم السماح لا يُعدّ.
/// السبب: انقطاع سلسلة طويلة بيوم مرض أو سفر أكثر لحظة يترك فيها الطفل التطبيق.
int streakDays(Iterable<DateTime> completions, DateTime now) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime before(DateTime d) => DateTime(d.year, d.month, d.day - 1);
  final days = completions.map(day).toSet();
  var cursor = day(now);
  if (!days.contains(cursor)) cursor = before(cursor);
  var n = 0;
  int? graceAt; // عدد الأيام المحسوبة عند آخر يوم سماح
  while (true) {
    if (days.contains(cursor)) {
      n++;
    } else if (n > 0 &&
        (graceAt == null || n - graceAt >= 7) &&
        days.contains(before(cursor))) {
      graceAt = n;
    } else {
      break;
    }
    cursor = before(cursor);
  }
  return n;
}

/// عدد الدروس المكتملة في يوم معيّن.
int lessonsOn(Iterable<DateTime> completions, DateTime dayOf) => completions
    .where((d) =>
        d.year == dayOf.year && d.month == dayOf.month && d.day == dayOf.day)
    .length;
