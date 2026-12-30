import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

/// ما يراه الطفل على الشاشة: الكلام والصور والألوان وكم امتلأ كل مؤشر.
List<String> _picture(WidgetTester t) {
  final all = <String>[];
  void walk(Element e) {
    switch (e.widget) {
      case RichText(:final text):
        all.add(text.toPlainText());
      case Image(:final image):
        all.add('$image');
      case ProgressIndicator(:final value):
        all.add('مؤشر $value');
      case Opacity(:final opacity):
        all.add('شفافية $opacity');
      case DecoratedBox(decoration: BoxDecoration(:final color)):
        all.add('لون $color');
    }
    e.debugVisitOnstageChildren(walk);
  }

  walk(t.binding.rootElement!);
  return all;
}

/// ما في [these] وليس في [others].
List<String> _less(List<String> these, List<String> others) {
  final left = [...others];
  return [
    for (final x in these)
      if (!left.remove(x)) x
  ];
}

/// الشاشات تبقى مفتوحة تحت الدرس، فما أتمّه الطفل يجب أن يظهر عليها حين يعود.
void main() {
  useWholeApp();

  for (final (age, hurried) in [
    (3, false),
    (6, false),
    (9, false),
    (13, false),
    (6, true),
    (13, true),
  ]) {
    testWidgets(
        'at age $age a finished session shows on every screen below it'
        '${hurried ? ', however fast the child leaves' : ''}', (t) async {
      final today = DateTime(2026, 12, 6, 12);
      await openApp(t, age, today, shows: find.byType(HomeScreen));
      // هدف الشهر للمراهقين وحدهم.
      await t.runAsync(() => app.read(settingsRepositoryProvider).write(
          goalKey(child),
          MonthlyGoal(
                  kind: GoalKind.lessons, target: 10, month: monthKey(today))
              .encode()));
      final router = app.read(routerProvider);
      final session =
          (await t.runAsync(() => app.read(todaySessionProvider.future)))!
              .session;

      Future<void> enter() async {
        await goTo(t, '/who');
        await goTo(t, '/home');
        for (final path in ['/course', '/session/${session.n}']) {
          router.push(path);
          await settle(t);
        }
      }

      // ما على كل شاشة، والطفل يرجع منها واحدة بعد أخرى.
      Future<Map<String, List<String>>> leave() async {
        final seen = <String, List<String>>{};
        for (final screen in ['الحصة', 'الخريطة', 'الرئيسية']) {
          if (seen.isNotEmpty) router.pop();
          await settle(t);
          seen[screen] = _picture(t);
        }
        return seen;
      }

      await enter();
      final before = await leave();
      await enter();
      for (final id in session.lessons) {
        await playLesson(t, id, hurried: hurried);
      }
      final after = await leave();
      // كما تظهر لمن يفتحها الآن.
      await enter();
      final fresh = await leave();
      for (final screen in fresh.keys) {
        expect(fresh[screen], isNot(before[screen]), reason: screen);
        expect(_less(after[screen]!, fresh[screen]!), isEmpty, reason: screen);
        expect(_less(fresh[screen]!, after[screen]!), isEmpty, reason: screen);
      }
      await closeApp(t);
    });
  }

  // ولمن لا يقرأ ميدالية بلا كلام، وقارئ الشاشة يقول اسمها.
  for (final (age, lesson) in [
    (3, 'bs_s010_t'),
    (6, 'a2_s008_f'),
    (9, 'n2_s052_f'),
    (13, 'm2_s002_f'),
  ]) {
    testWidgets('at age $age the badge of the first lesson comes as a medal',
        (t) async {
      final spoken = t.ensureSemantics();
      await openApp(t, age, DateTime(2026, 12, 6, 12),
          shows: find.byType(HomeScreen));
      const name = 'شارة «أول درس»';
      final medal = find.byKey(const Key('won_first_lesson'));
      final seen = <(bool, bool, bool)>[];
      // والإعادة لا تأتي بها ثانية.
      for (var i = 0; i < 2; i++) {
        await playLesson(t, lesson, seen: (at) async {
          if (!at.contains('reward')) return;
          await t.pump(const Duration(seconds: 2));
          seen.add((
            t.any(medal),
            t.any(find.text(name)),
            t.any(find.bySemanticsLabel(name)),
          ));
        });
        await goTo(t, '/home');
      }
      expect(seen, [(true, age > 4, true), (false, false, false)]);
      await closeApp(t);
      spoken.dispose();
    });
  }
}
