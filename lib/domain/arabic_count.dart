import 'arabic_digits.dart';

/// المعدود بعد رقمه كما تكتبه العربية: «درس واحد»، «درسان»، «3 دروس»، «11 درسًا»،
/// «100 درس». و[hundred] لما على رأس المئة إن اختلف عن [many].
String counted(int n, String one, String two, String few, String many,
    [String? hundred]) {
  if (n == 1) return one;
  if (n == 2) return two;
  final word = switch (n % 100) {
    >= 3 && <= 10 => few,
    >= 11 => many,
    _ => hundred ?? many,
  };
  return '${displayDigits(n)} $word';
}

String lessonCount(int n) =>
    counted(n, 'درس واحد', 'درسان', 'دروس', 'درسًا', 'درس');

String yearCount(int n) => counted(n, 'سنة واحدة', 'سنتان', 'سنوات', 'سنة');

String minuteCount(int n) =>
    counted(n, 'دقيقة واحدة', 'دقيقتان', 'دقائق', 'دقيقة');

String timesCount(int n) => counted(n, 'مرة واحدة', 'مرتين', 'مرات', 'مرة');

/// منصوبةً: «تدرّب يومين»، «أتعلّم 10 أيام».
String dayCount(int n) =>
    counted(n, 'يومًا واحدًا', 'يومين', 'أيام', 'يومًا', 'يوم');

/// مجرورةً: «3 من 4 حصص»، «7 من 15 حصة».
String sessionCount(int n) => counted(n, 'حصة', 'حصتين', 'حصص', 'حصة');
