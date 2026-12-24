import 'dart:io';

import 'package:buraq/domain/arabic_count.dart';
import 'package:flutter_test/flutter_test.dart';

/// كلام التطبيق كله في lib/، بمكانه (التعليقات ليست منه).
Iterable<(String, String)> _words() sync* {
  final literal =
      RegExp("'(?:\\\\.|[^'\\\\\\n])*'" '|"(?:\\\\.|[^"\\\\\\n])*"');
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  for (final f in files) {
    for (final (i, line) in f.readAsLinesSync().indexed) {
      if (line.trimLeft().startsWith('//')) continue;
      for (final m in literal.allMatches(line)) {
        yield ('${f.path}:${i + 1}', m[0]!);
      }
    }
  }
}

void main() {
  test('a counted word follows its number', () {
    expect([
      for (final n in [0, 1, 2, 3, 10, 11, 70, 100, 103, 111]) lessonCount(n)
    ], [
      '0 درس',
      'درس واحد',
      'درسان',
      '3 دروس',
      '10 دروس',
      '11 درسًا',
      '70 درسًا',
      '100 درس',
      '103 دروس',
      '111 درسًا',
    ]);
    expect([
      for (final n in [1, 2, 6, 10, 11, 14]) yearCount(n)
    ], [
      'سنة واحدة',
      'سنتان',
      '6 سنوات',
      '10 سنوات',
      '11 سنة',
      '14 سنة',
    ]);
    expect([
      for (final n in [0, 1, 2, 5, 45, 120]) minuteCount(n)
    ], [
      '0 دقيقة',
      'دقيقة واحدة',
      'دقيقتان',
      '5 دقائق',
      '45 دقيقة',
      '120 دقيقة',
    ]);
    expect([
      for (final n in [1, 2, 3, 12]) sessionCount(n)
    ], [
      'حصة',
      'حصتين',
      '3 حصص',
      '12 حصة',
    ]);
  });

  test('the app speaks written Arabic, the same everywhere', () {
    final spoken = RegExp(
        '(?<![ء-ي])(ده|دي|اللي|عشان|علشان|مفيش|مفيهوش|لسه|بتاع|بتاعك|إزاي|كده|'
        'كمان|الجاي|الجاية|مش|دلوقتي|عايز|ابعتوا|هنطلب|خلّص|خلّصت|خلّصها|'
        'رجع بعد|قربت|ركن الوالدين)(?![ء-ي])');
    expect([
      for (final (at, text) in _words())
        if (spoken.firstMatch(text) case final m?) '$at: ${m[0]} في $text'
    ], isEmpty);
  });

  test('what parents read of their child suits a girl too', () {
    // فعل أو ضمير لغائب مذكّر بلا «طفلك» معه يصف البنت وصف الولد.
    final report = RegExp('child_report_screen|hifz_seals_screen|'
        'domain/(skills|game_report|trial_summary)');
    final him = RegExp(
        '(?<![ء-ي])(أنهى|أتقن|أتمّ|أتمّها|يُتمّ|كتب \\\$|بدأ فيها|'
        'لم يبدأ|يتقدّم|يتدرّب|تدرّب|يجرّب|يجرّبها|يلعبه|عاد|تقدّمه|سنّه|حفظه|'
        'منه|بجانبه|أمامه|اسأله|حدّثه|شجّعه|شاركه|ناقشه|دعه|يخطئ|يحفظ|ملّ|'
        'تعثّر|أنجزها|تعلّمه)(?![ء-ي])');
    expect([
      for (final (at, text) in _words())
        if (report.hasMatch(at) && !text.contains('طفلك'))
          if (him.firstMatch(text) case final m?) '$at: ${m[0]} في $text'
    ], isEmpty);
  });

  test('no one is shown the words of a programmer', () {
    final arabic = RegExp('[ء-ي]');
    // [forParents] فيه الاسم ليستبدله، وسجل المصادر نفسه في parents_corner_test.
    const swapped = "'صاحب المشروع'";
    expect([
      for (final (at, text) in _words())
        if (text != swapped &&
            arabic.hasMatch(text) &&
            RegExp(r'\$e\b|Firebase|في المشروع|صاحب المشروع').hasMatch(text))
          '$at: $text'
    ], isEmpty);
  });
}
