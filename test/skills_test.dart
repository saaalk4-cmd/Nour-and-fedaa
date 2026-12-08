import 'package:buraq/data/models/child.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/skills.dart';
import 'package:buraq/features/parent/child_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

SkillStat _s(String id, int done, int total) =>
    SkillStat(id: id, title: id, done: done, total: total);

void main() {
  test('weakest skill: lowest share done, ties go to the earlier one', () {
    expect(weakestSkill([_s('a', 0, 4), _s('b', 0, 2)])!.id, 'a');
    expect(weakestSkill([_s('a', 2, 4), _s('b', 1, 4)])!.id, 'b');
    // المكتمل والفارغ لا يُختاران.
    expect(
        weakestSkill([_s('a', 4, 4), _s('b', 0, 0), _s('c', 3, 4)])!.id, 'c');
    expect(weakestSkill([_s('a', 4, 4)]), isNull);
  });

  test('skill level labels', () {
    expect(skillLevelLabel(_s('a', 0, 4)), 'لم يبدأ بعد');
    expect(skillLevelLabel(_s('a', 1, 4)), 'بدأ فيها');
    expect(skillLevelLabel(_s('a', 2, 4)), 'يتقدّم جيدًا');
    expect(skillLevelLabel(_s('a', 4, 4)), 'أتمّها');
  });

  test('weekly tip changes by week and fits the age', () {
    final w1 = weeklyTip(AgeBand.atfal, DateTime(2026, 12, 1));
    final w2 = weeklyTip(AgeBand.atfal, DateTime(2026, 12, 8));
    expect(w1, isNot(w2));
    expect(weeklyTip(AgeBand.atfal, DateTime(2026, 12, 2)), w1);
    expect(weeklyTip(AgeBand.murahiqun, DateTime(2026, 12, 1)), isNot(w1));
  });

  testWidgets('report shows the skills map, the focus skill and a weekly tip',
      (t) async {
    reportNow = () => DateTime(2026, 12, 6);
    addTearDown(() => reportNow = DateTime.now);
    final child = Child(
        id: 1,
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - 9,
        birthMonth: 1);
    final report = ChildReport(
      child: child,
      days: [for (var i = 6; i >= 0; i--) (DateTime(2026, 12, 6 - i), 5)],
      bySection: const {'قرآني': 3},
      recent: const [],
      badges: const [],
      skills: [
        const SkillStat(id: 'quran', title: 'قرآني', done: 3, total: 6),
        const SkillStat(id: 'prayer', title: 'صلاتي', done: 0, total: 5),
        const SkillStat(id: 'adhkar', title: 'أذكاري', done: 0, total: 0),
      ],
    );
    t.view.physicalSize = const Size(1080, 3600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [childReportProvider(1).overrideWith((_) async => report)],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: ChildReportScreen(childId: 1)),
      ),
    ));
    // التقرير بقى بطاقات أطول: شاشة طويلة عشان كل البطاقات تتبني.
    t.view.physicalSize = const Size(800, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('skill_quran')), findsOneWidget);
    expect(find.byKey(const Key('skill_prayer')), findsOneWidget);
    expect(find.byKey(const Key('skill_adhkar')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const Key('skill_prayer')),
            matching: find.byKey(const Key('skill_focus'))),
        findsOneWidget);
    expect(find.text('يتقدّم جيدًا (3 من 6)'), findsOneWidget);
    expect(find.text(weeklyTip(AgeBand.nashia, DateTime(2026, 12, 6))),
        findsOneWidget);
  });
}
