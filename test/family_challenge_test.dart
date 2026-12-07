import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/family_challenge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the week starts on Saturday', () {
    // الأربعاء 2 ديسمبر 2026 ← السبت 28 نوفمبر
    expect(weekStart(DateTime(2026, 12, 2, 15)), DateTime(2026, 11, 28));
    expect(weekStart(DateTime(2026, 11, 28, 9)), DateTime(2026, 11, 28));
    expect(weekStart(DateTime(2026, 11, 27, 23)), DateTime(2026, 11, 21));
  });

  test('a session counts in the week its last lesson was finished', () {
    const course = [
      CourseSession(n: 1, unit: 1, unitTitle: 'u', lessons: ['a', 'b']),
      CourseSession(n: 2, unit: 1, unitTitle: 'u', lessons: ['c', 'd']),
      CourseSession(n: 3, unit: 1, unitTitle: 'u', lessons: ['e', 'f']),
    ];
    final since = DateTime(2026, 11, 28);
    final at = {
      'a': DateTime(2026, 11, 26), 'b': DateTime(2026, 11, 29), // يُعدّ
      'c': DateTime(2026, 11, 20),
      'd': DateTime(2026, 11, 21), // الأسبوع الماضي
      'e': DateTime(2026, 11, 30), // ناقص درس
    };
    expect(sessionsFinishedSince(course, at, since), 1);
  });

  test('goal reached and progress fraction', () {
    const c = FamilyChallenge(done: 5, goal: 4, kids: 2);
    expect(c.reached, isTrue);
    expect(c.fraction, 1);
    expect(const FamilyChallenge(done: 1, goal: 4, kids: 2).fraction, 0.25);
  });
}
