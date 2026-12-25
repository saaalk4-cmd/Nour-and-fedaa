import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:buraq/features/lesson/quran_hadith_steps.dart';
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

/// يلعب الطفل درس [id] كله، ويعود إلى الشاشة التي فتحه منها. و[hurried] لا ينتظر:
/// يخرج من شاشة النجوم أول ما تظهر، والحفظ لم ينتهِ.
Future<void> _play(WidgetTester t, String id, {required bool hurried}) async {
  work.again.clear();
  app.read(routerProvider).push('/lesson/$id');
  await settle(t);
  final lesson = (await t.runAsync(() => app.read(lessonProvider(id).future)))!;
  for (final step in lesson.steps) {
    switch (step.type) {
      case StepType.listen:
        await t.tap(key('listen_button'));
      case StepType.repeat:
        while (key('next_button').evaluate().isEmpty) {
          await t.tap(key('repeat_button'));
          await t.pump();
        }
      case StepType.choose:
        await t.tap(key('option_${step.answer}'));
      case StepType.surah:
        t.widget<SurahStepView>(find.byType(SurahStepView)).onDone();
      case StepType.match:
        t.widget<MatchStepView>(find.byType(MatchStepView)).onSolved();
      case StepType.order:
        t.widget<OrderStepView>(find.byType(OrderStepView)).onSolved();
      case StepType.memory:
        t.widget<MemoryStepView>(find.byType(MemoryStepView)).onSolved();
      case StepType.trace:
        t.widget<TraceStepView>(find.byType(TraceStepView)).onSolved();
      case StepType.hadith || StepType.ayah || StepType.read:
        break;
      case StepType.reward:
        await t.tap(key('finish_button'));
        if (hurried) {
          // أُغلقت الشاشة قبل أن يردّ الحفظ.
          await t.pump();
          await t.pump(const Duration(seconds: 1));
        }
        // حتى يصل ما حُفظ إلى الشاشات التي تحت الدرس.
        await until(t, () => work.again.contains(selectedChildProvider));
        await settle(t);
        return;
    }
    await settle(t);
    await t.tap(key('next_button'));
    hurried ? await t.pump() : await settle(t);
  }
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
        await _play(t, id, hurried: hurried);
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
}
