/// الأيام من يوم [from] إلى يوم [to]، بلا ساعات: يوم تغيير الساعة (التوقيت
/// الصيفي في مصر) 23 ساعة أو 25، فلا يصح حسابه بقسمة الساعات.
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;
