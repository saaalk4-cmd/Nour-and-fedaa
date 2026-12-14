import 'package:hijri/hijri_calendar.dart';

import 'arabic_digits.dart';

/// تاريخ هجري بتقويم أم القرى (حزمة hijri، رخصة BSD).
/// قد يختلف يومًا عن رؤية الهلال في بعض البلاد؛ لذلك يعدّل الأهل أول رمضان،
/// وتظهر بطاقات المناسبات لأيام لا ليوم واحد حيث أمكن.
class HijriDate {
  const HijriDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static const monthNames = [
    'محرّم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوّال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthName => monthNames[month - 1];

  /// اسم الشهر بعد حرف جر: «من ذي الحجة»، «في ذي القعدة».
  static String monthAfterPreposition(int month) {
    final m = monthNames[month - 1];
    return m.startsWith('ذو ') ? 'ذي ${m.substring(3)}' : m;
  }

  /// مثل: «1 شوّال 1448».
  String get label => '${displayDigits(day)} $monthName ${displayDigits(year)}';

  /// null خارج مدى جدول أم القرى (١٣٥٦–١٥٠٠ هـ تقريبًا).
  static HijriDate? of(DateTime d) {
    try {
      final h = HijriCalendar.fromDate(DateTime(d.year, d.month, d.day));
      if (h.hMonth < 1 || h.hMonth > 12 || h.hDay < 1) return null;
      return HijriDate(h.hYear, h.hMonth, h.hDay);
    } catch (_) {
      return null;
    }
  }

  /// اليوم الميلادي لتاريخ هجري، أو null خارج المدى.
  static DateTime? toGregorian(int year, int month, int day) {
    try {
      final g = HijriCalendar().hijriToGregorian(year, month, day);
      return DateTime(g.year, g.month, g.day);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year-$month-$day';
}

/// أسماء الشهور الميلادية كما تُكتب في مصر.
const gregorianMonthNames = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// مثل: «9 مارس 2027».
String gregorianLabel(DateTime d) =>
    '${displayDigits(d.day)} ${gregorianMonthNames[d.month - 1]} ${displayDigits(d.year)}';
