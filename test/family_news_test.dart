import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/notifications/reminder_scheduler.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/hifz_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/data/sync/sync_service.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/domain/reminders.dart';
import 'package:buraq/features/home/graduation_screen.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/kids_home.dart';
import 'package:buraq/features/home/tween_home.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/asked.dart';
import 'helpers/every_screen.dart';
import 'helpers/shown.dart';
import 'helpers/whole_app.dart';

/// ما على الشاشة كله.
List<String> _shown(WidgetTester t) => [
      for (final e
          in find.byWidgetPredicate((w) => shown(w) != null).evaluate())
        shown(e.widget)!,
    ];

/// ما في [now] وليس في [then].
List<String> _less(List<String> now, List<String> then) {
  final left = [...then];
  return [
    for (final x in now)
      if (!left.remove(x)) x,
  ];
}

/// محتواها جديد كلما فُتحت، ولا تعرض من بيانات الأسرة شيئًا.
const _random = {
  '/qaida/forms',
  '/balloons',
  '/words',
  '/sentences',
  '/word-search',
  '/review/quiz/112',
  '/memory',
};

/// سحابة قد لا يُقرأ ما فيها ([silent])، ويصل إليها ما يُرسل.
class _Cloud extends MemoryCloudStore {
  var silent = false;

  @override
  Future<List<Map<String, dynamic>>> loadChildren(String uid) async =>
      silent ? throw Exception('unavailable') : super.loadChildren(uid);
}

/// ما فعله الطفل على هاتف أمه، والتطبيق مفتوح على هاتف أبيه: يراه في الصفحة التي
/// هو فيها كما يراه من يفتحها الآن. وما اختاره له أهله هنا يصل إلى الهاتف الآخر.
void main() {
  useWholeApp();
  final noon = DateTime(2026, 12, 6, 12);

  late _Cloud cloud;
  setUp(() => cloud = _Cloud());

  /// حساب الأسرة، وفيه ما على هذا الهاتف. و[scheduler]: ما يُذكَّر به ولي الأمر.
  Future<void> open(WidgetTester t, int age,
          {ReminderScheduler? scheduler, Future<void> Function()? first}) =>
      openApp(t, age, noon, shows: find.byType(HomeScreen), also: [
        ...hisAccount(SignInMethod.email, cloud),
        firebaseReadyProvider.overrideWithValue(true),
        if (scheduler != null)
          reminderSchedulerProvider.overrideWithValue(scheduler),
      ], first: () async {
        await first?.call();
        await SyncService(uid: 'u1', store: cloud).pushAll();
      });

  /// أتمّ الطفل [lessons] على الهاتف الآخر.
  void learned(Iterable<String> lessons,
      {Map<String, dynamic> also = const {}}) {
    final now = DateTime.now().toIso8601String();
    addToChild(cloud.children['u1']!.values.single, {
      'progress': {
        for (final id in lessons)
          id: {'status': 'done', 'score': 3, 'completed_at': now},
      },
      'review': {
        for (final id in lessons) id: {'box': 1, 'due_day': '2026-12-01'},
      },
      ...also,
    });
  }

  /// على كل صفحة من [pages] يصل جديد: الدرس التالي من المنهج، ونصيبها من دروس الفئة
  /// كلها، ومراجعتها، وختم سورة، وما غيّره ولي الأمر في لوحته. و[changing]: ما لا بد
  /// أن يتغيّر منها.
  Future<void> follow(WidgetTester t, int age, Iterable<String> pages,
      {required List<String> changing}) async {
    late final Map<String, String> ofSection;
    late final List<String> lessons, course;
    late final List<int> surahs;
    await open(t, age, first: () async {
      final band = bandForAge(age), all = app.read(lessonRepositoryProvider);
      // لكل صفحة قسم درس من دروسه لا يصل قبلها.
      ofSection = {
        for (final s in (await all.idsBySection(band)).entries)
          s.key: s.value.last
      };
      lessons = [
        for (final id in await all.idsOf(band))
          if (!ofSection.containsValue(id)) id
      ];
      surahs = (await HifzRepository().index()).order;
      final kid = (await app.read(childRepositoryProvider).byId(child))!;
      course = [
        for (final s in await app.read(sessionRepositoryProvider).forChild(kid))
          ...s.lessons
      ];
      await app.read(settingsRepositoryProvider).write(
          goalKey(child),
          MonthlyGoal(
                  kind: GoalKind.lessons, target: 900, month: monthKey(noon))
              .encode());
    });
    // الرئيسية تحت كل صفحة، وهي تسأل عن الجديد.
    app.listen(familySyncProvider, (_, __) {});
    final stale = <String>[], changed = <String>[];
    for (final (i, path) in pages.indexed) {
      await goTo(t, path);
      final before = _shown(t);
      learned([
        course[i],
        for (var n = i; n < lessons.length; n += pages.length) lessons[n],
        if (ofSection[path.split('/').last] case final id?) id,
      ], also: {
        'badges': {
          '${HifzRepository.sealPrefix}${surahs[i % surahs.length]}':
              DateTime.now().toIso8601String(),
        },
      });
      cloud.settings['u1'] = {
        'daily_limit_min': 15 + 5 * i,
        'sections_off': [i.isOdd ? 'akhlaq' : 'adhkar'],
      };
      app.invalidate(familySyncProvider);
      await settle(t);
      final open = _shown(t);
      await goTo(t, '/adhkar-cards');
      await goTo(t, path);
      final again = _shown(t);
      if (_less(open, again) case final old
          when old.isNotEmpty || _less(again, open).isNotEmpty) {
        stale.add('$path: بقي $old ولم يظهر ${_less(again, open)}');
      }
      if (!listEquals(before, open)) changed.add(path);
    }
    await closeApp(t);
    expect(stale, isEmpty, reason: stale.join('\n'));
    expect(changed, containsAll(changing));
  }

  for (final age in [3, 6, 9, 13]) {
    testWidgets(
        'at age $age what comes from the other phone shows at once',
        (t) => follow(t, age, screensForAge(age), changing: [
              '/home',
              '/session/1',
              '/hifz',
              if (age > 4) '/listen', // للبراعم قمر وصورة لا يتغيّران
              '/achievements',
              for (final page in screensForAge(age))
                if (page.startsWith('/section/')) page,
            ]));
  }

  testWidgets('what comes from the other phone shows on the other screens',
      (t) async {
    await follow(
        t, 9, screensForAll(1).where((page) => !_random.contains(page)),
        changing: [
          '/course',
          '/garden',
          '/goal',
          '/parent/dashboard',
          '/parent/report/1',
          '/parent/hifz/1',
        ]);
  });

  testWidgets('and the parents are reminded of the session he has reached',
      (t) async {
    final scheduler = NoopReminderScheduler();
    late final List<CourseSession> course;
    await open(t, 9, scheduler: scheduler, first: () async {
      await app
          .read(settingsRepositoryProvider)
          .setReminderSettings(const ReminderSettings(daily: true));
      final kid = (await app.read(childRepositoryProvider).byId(child))!;
      course = await app.read(sessionRepositoryProvider).forChild(kid);
    });
    expect(scheduler.scheduled.last.body, contains('الحصة 1 '));
    learned(course.first.lessons);
    app.invalidate(familySyncProvider);
    await settle(t);
    expect(scheduler.scheduled.last.body, contains('الحصة 2 '));
    await closeApp(t);
  });

  group('a track the parents choose on the other phone shows at home:', () {
    Future<void> chose(WidgetTester t, AgeBand band) async {
      addToChild(cloud.children['u1']!.values.single, {
        'band_override': band.name,
        'course_level': null,
        'placement': <String, dynamic>{},
        'chosen_at': DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 1))
            .toIso8601String(),
      });
      app.invalidate(familySyncProvider);
      await settle(t);
    }

    testWidgets('a higher one, and he is greeted', (t) async {
      await open(t, 6);
      await chose(t, AgeBand.nashia);
      expect(find.byType(GraduationScreen), findsOneWidget);
      await t.ensureVisible(key('graduation_continue'));
      await t.tap(key('graduation_continue'));
      await settle(t);
      expect(find.byType(TweenHome), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('a lower one', (t) async {
      await open(t, 9);
      expect(find.byType(TweenHome), findsOneWidget);
      await chose(t, AgeBand.atfal);
      expect(find.byType(KidsHome), findsOneWidget);
      await closeApp(t);
    });
  });

  group('what is chosen here reaches the family before it has answered:', () {
    Map<String, dynamic> kid(String name) => cloud.children['u1']!.values
        .singleWhere((d) => d['nickname'] == name, orElse: () => const {});

    /// هاتف لم تصله بعد بيانات الأسرة.
    Future<void> alone(WidgetTester t, int age, String path,
        {Future<void> Function()? first}) async {
      await open(t, age, first: first);
      cloud.silent = true;
      // خدمة جديدة لم تعرف ما في السحابة.
      app.invalidate(syncServiceProvider);
      await goTo(t, path);
    }

    Future<void> tap(WidgetTester t, Finder what) async {
      await t.ensureVisible(what);
      await t.tap(what);
      await settle(t);
    }

    testWidgets('the track of a new child', (t) async {
      await alone(t, 9, '/onboarding/child');
      app.read(childDraftProvider.notifier).state = ChildDraft(
          nickname: 'قمر', birthYear: DateTime.now().year - 6, birthMonth: 1);
      await goTo(t, '/onboarding/band');
      await tap(t, find.byKey(const ValueKey('band_nashia')));
      await tap(t, find.text('تأكيد'));
      expect(kid('قمر')['band_override'], 'nashia');
      await closeApp(t);
    });

    testWidgets('the level he was found to be at', (t) async {
      await alone(t, 9, '/onboarding/check');
      await tap(t, key('surahs_next'));
      while (key('skip_question').evaluate().isNotEmpty) {
        await tap(t, key('skip_question'));
      }
      expect(kid('نجمة')['placement'], isNotEmpty);
      await closeApp(t);
    });

    testWidgets('the level he moves up to', (t) async {
      await alone(t, 9, '/home', first: () async {
        final kid = (await app.read(childRepositoryProvider).byId(child))!;
        for (final s
            in await app.read(sessionRepositoryProvider).forChild(kid)) {
          for (final id in s.lessons) {
            await app
                .read(progressRepositoryProvider)
                .complete(childId: child, lessonId: id, stars: 3);
          }
        }
      });
      await tap(t, key('level_up_button'));
      expect(kid('نجمة')['course_level'], 'nashia2');
      await closeApp(t);
    });

    testWidgets('the track his parents change', (t) async {
      await alone(t, 9, '/parent/dashboard');
      await tap(t, key('band_atfal_$child'));
      expect(kid('نجمة')['band_override'], 'atfal');
      await closeApp(t);
    });

    testWidgets('the seal they take off', (t) async {
      await alone(t, 9, '/parent/hifz/1', first: () async {
        await app.read(hifzRepositoryProvider).seal(child, 112);
      });
      expect(kid('نجمة')['badges'], contains('hifz_112'));
      await tap(t, key('unseal_112'));
      await tap(t, key('unseal_confirm'));
      expect(kid('نجمة')['badges'], isNot(contains('hifz_112')));
      expect(kid('نجمة')['lifted'], contains('hifz_112'));
      await closeApp(t);
    });
  });

  testWidgets('choosing the track he is already on keeps his level', (t) async {
    await open(t, 9, first: () async {
      await app
          .read(childRepositoryProvider)
          .setCourseLevel(child, CourseLevel.nashia2);
    });
    await goTo(t, '/parent/dashboard');
    for (final chip in ['band_auto_$child', 'band_nashia_$child']) {
      await t.tap(key(chip));
      await settle(t);
      final kid = app.read(childrenProvider).value!.single;
      expect(kid.course(), CourseLevel.nashia2, reason: chip);
    }
    await closeApp(t);
  });
}
