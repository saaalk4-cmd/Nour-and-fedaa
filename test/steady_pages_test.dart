import 'dart:async';

import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/core/widgets/when_ready.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/occasions.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/domain/reminders.dart';
import 'package:buraq/features/coloring/coloring_screens.dart';
import 'package:buraq/features/hifz/lantern.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/every_screen.dart';
import 'helpers/months_of_use.dart';
import 'helpers/whole_app.dart';

typedef _Look = List<(String, int)>;
typedef _Data = ProviderBase<Object?>;

/// ما يراه الطفل من [w]: كلام بلونه، وصورة، وما يُرسم بقدر.
String? _shown(Widget w) => switch (w) {
      RichText(:final text) =>
        '${text.toPlainText()} ${text.style?.color?.toARGB32().toRadixString(16)}',
      Image(:final image) => '$image',
      GlossyBar(:final value) => 'شريط $value',
      ProgressIndicator(:final value?) => 'مؤشر $value',
      Switch(:final value) => 'مفتاح $value',
      SurahLantern(:final glow) => 'فانوس نوره $glow',
      FillLayer(:final fills) => 'رسمة ألوانها $fills',
      _ => null,
    };

/// كل ما على الشاشة، وبُعده عن أعلاها.
_Look _seen(WidgetTester t) {
  final screen = Offset.zero & t.view.physicalSize;
  return [
    for (final e in find.byWidgetPredicate((w) => _shown(w) != null).evaluate())
      if (e.renderObject! as RenderBox case final box)
        if (box.localToGlobal(Offset.zero) & box.size case final Rect at
            when at.overlaps(screen))
          (_shown(e.widget)!, at.top.round()),
  ];
}

/// حفظ لا ينتهي أبدًا.
class _StuckSave extends ProgressRepository {
  @override
  Future<int> complete(
          {required int childId,
          required String lessonId,
          required int stars,
          int? mistakes,
          DateTime? now}) =>
      Completer<int>().future;
}

/// ما على الشاشة بعد أن تنتهي الحركة، وقبل أن يصل جديد: قراءة البيانات تحتاج
/// وقتًا حقيقيًا.
Future<_Look> _look(WidgetTester t) async {
  // ما لا ينتظر شيئًا يظهر أولًا، ثم تنتهي حركته.
  Future<void> frames() async {
    for (var i = 0; i < 3; i++) {
      await t.pump();
    }
  }

  await frames();
  // نظرتان أقصر من صبر WhenReady.
  await t.pump(const Duration(milliseconds: 1400));
  // وسهم «يوجد المزيد» يأتي بعد أن يُعرف طول الصفحة.
  await frames();
  return _seen(t);
}

/// تمرّ أجزاء من الثانية حتى يصحّ [what]، ولا يتحرك شيء إلا بما وصل.
Future<void> _arrives(WidgetTester t, bool Function() what) async {
  for (var i = 0; i < 2000 && !what(); i++) {
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump();
  }
}

/// حتى يصل كل ما لم يُحجز.
Future<void> _quiet(WidgetTester t) async {
  var same = 0, last = -1;
  await _arrives(t, () {
    final n = t.allElements.length;
    same = n == last && work.now.isEmpty ? same + 1 : 0;
    last = n;
    return same > 6;
  });
}

/// ما في [was] وليس في [now].
_Look _lost(_Look was, _Look now) {
  final left = [...now];
  return [
    for (final x in was)
      if (!left.remove(x)) x,
  ];
}

/// كلام لم يتغيّر، وتغيّر مكانه.
List<String> _pushed(_Look was, _Look now) => [
      for (final (words, at) in was)
        if ((
          was.where((x) => x.$1 == words).length,
          [
            for (final x in now)
              if (x.$1 == words) x.$2
          ],
        )
            case (1, [final to]) when to != at)
          '«$words» من $at إلى $to',
    ];

/// الصفحة نفسها: أطول ما يُمرَّر على الشاشة من فوق إلى تحت.
ScrollPosition? _page(WidgetTester t) {
  ScrollPosition? page;
  for (final s in t.stateList<ScrollableState>(find.byType(Scrollable))) {
    final p = s.position;
    if (p.axis != Axis.vertical || !p.hasContentDimensions) continue;
    if (p.viewportDimension > (page?.viewportDimension ?? 0)) page = p;
  }
  return page;
}

/// [data] وكل ما تُحسب منه.
Set<_Data> _sources(Iterable<_Data> data) {
  final found = <_Data>{};
  void add(ProviderElementBase<Object?> e) {
    if (found.add(e.origin)) e.visitAncestors(add);
  }

  for (final e in app.getAllProviderElements().toList()) {
    if (data.contains(e.origin)) add(e);
  }
  return found;
}

/// ما تعمل به الرئيسية من بيانات ولا تنتظره قبل أن تظهر بطاقاتها.
List<String> _unawaited(WidgetTester t) {
  final data = t.widget<WhenReady>(find.byType(WhenReady)).data;
  final awaited = {
    ..._sources(data.cast<_Data>()),
    // يبدأ مع التطبيق نفسه، ولا تعرض منه شيئًا.
    accountProvider,
    childrenProvider,
    contentPauseBootProvider,
    offlinePrefetchProvider,
    reminderBootProvider,
    reportsBootProvider,
  };
  return [
    for (final e in app.getAllProviderElements().toList())
      if (!awaited.contains(e.origin))
        if (app.read(e.origin) case final AsyncValue<Object?> v)
          '${e.origin} $v',
  ];
}

/// ما تسأل عنه الصفحة المفتوحة، نوعًا نوعًا، ومع كل نوع ما يُحسب منه، فلا يصل
/// قبله. وإن سألت عن أكثر من واحد من نوع، فمرة يصل أولها ويتأخر باقيه.
List<Set<_Data>> _pieces() {
  final kinds = <Object, Set<_Data>>{};
  for (final p in app.asked) {
    // الطفل وإخوته معروفون قبل أن تُفتح أي صفحة.
    if (p == selectedChildProvider || p == childrenProvider) continue;
    (kinds[p.from ?? p] ??= {}).add(p);
  }
  return [
    for (final kind in kinds.values)
      for (final late in [kind, if (kind.length > 1) kind.skip(1).toSet()])
        {
          for (final p in app.asked)
            if (_sources([p]).any(late.contains)) p,
        },
  ];
}

Future<void> _months(int age) => monthsOfUse(switch (age) {
      < 5 => CourseLevel.buraem,
      < 8 => CourseLevel.atfal2,
      < 12 => CourseLevel.nashia2,
      _ => CourseLevel.murahiqun2,
    });

/// ما رآه الطفل في صفحة يبقى في مكانه: لا بطاقة تأتي متأخرة فتدفع ما تحتها وهو
/// يهمّ بلمسه، ولا بطاقة تفرغ حين تخرج من الشاشة ثم تطول حين يرجع إليها.
void main() {
  useWholeApp();

  final waiting = find.byWidgetPredicate(
      (w) => w is CircularProgressIndicator && w.value == null);

  /// يفتح التطبيق لطفل له شهور، ومعه أخ لم تُفتح رئيسيته منذ بدأ التطبيق.
  Future<void> open(WidgetTester t, int age, {required double height}) =>
      openApp(t, age, DateTime(2026, 12, 6, 12),
          shows: find.byType(HomeScreen),
          screen: Size(360, height), first: () async {
        await _months(age);
        final brother = await app.read(childRepositoryProvider).add(ChildDraft(
            nickname: 'نور',
            birthYear: DateTime.now().year - 9,
            birthMonth: 1));
        // إعدادات غيّرها الأهل، فلا تشبه ما يظهر قبل أن تُقرأ.
        final settings = app.read(settingsRepositoryProvider);
        await settings.setSectionEnabled(SectionIds.akhlaq, false);
        await settings.setReminderSettings(
            const ReminderSettings(daily: true, hour: 20, weekly: true));
        for (final MapEntry(:key, :value) in {
          OccasionCalendar.settingKey: '1',
          'ramadan_start': '2027-02-09',
          PrayerLog.key(brother): const PrayerLog()
              .toggle(DateTime(2026, 12, 6), Prayer.fajr)
              .encode(),
        }.entries) {
          await settings.write(key, value);
        }
      });

  /// كل صفحة من [pages] تأتي كاملة، أيًّا كان ما تأخر من بياناتها: ما ظهر منها
  /// يبقى كما هو حين يصل الباقي، ولا يضيع ما كان يظهر لو لم يتأخر شيء.
  Future<void> comesOnce(
      WidgetTester t, int age, List<String> Function(int child) pages) async {
    await open(t, age, height: 4000);
    final wrong = <String>[];
    for (final path in pages(child)) {
      void note(String what, List<Object> seen) {
        if (seen.isNotEmpty) wrong.add('$path $what: ${seen.join('، ')}');
      }

      /// يفتح الصفحة و[late] وحده متأخر عنها.
      Future<_Look> opened([Set<_Data> late = const {}]) async {
        await goTo(t, '/who');
        app.asked.clear();
        app.delay(late);
        app.read(routerProvider).go(path);
        await t.pump();
        if (late.isNotEmpty) await _quiet(t);
        final first = await _look(t);
        final waited = waiting.evaluate().isNotEmpty;
        app.arrive();
        await settle(t);
        final last = _seen(t);
        final what = late.isEmpty ? 'كل شيء' : late.first;
        if (waited) {
          // من رأى دائرة الانتظار عرف أن الباقي آتٍ، فلا يدفع ما يراه معها.
          note('دفعه $what', _pushed(first, last));
        } else {
          note('ذهب حين وصل $what', _lost(first, last));
          note('جاء حين وصل $what', _lost(last, first));
        }
        return last;
      }

      // «جديد» على الردود تظهر مرة واحدة.
      if (path == '/ask') await goTo(t, path);
      await opened();
      final pieces = _pieces();
      // وما تعرضه لو كان كل شيء جاهزًا قبل أن تُفتح.
      final ready = [for (final p in app.asked) app.listen(p, (_, __) {})];
      final always = await opened();
      for (final x in ready) {
        x.close();
      }
      // هذه تختار كلماتها عشوائيًا، ونجوم الطفل فيها ثابتة.
      if (const {'/words', '/sentences', '/word-search', '/review/quiz/112'}
          .contains(path)) {
        always.removeWhere((x) => !x.$1.contains('icons/star.png'));
      }
      for (final late in pieces) {
        note('ضاع لأن ${late.first} تأخر', _lost(always, await opened(late)));
      }
    }
    expect(wrong, isEmpty, reason: wrong.join('\n'));
    await closeApp(t);
  }

  /// ينزل الطفل في كل صفحة من [pages] ثم يرجع، فيجد كل شيء في مكانه.
  Future<void> staysPut(
      WidgetTester t, int age, List<String> Function(int child) pages) async {
    await open(t, age, height: 640);
    final moved = <String>[];
    for (final path in pages(child)) {
      await goTo(t, path);
      final page = _page(t);
      if (page == null) continue;
      final down = [(page.pixels, _seen(t))];
      // قائمة المصادر أطول من أن تُقطع كلها.
      while (page.pixels < page.maxScrollExtent && down.length < 12) {
        page.jumpTo((page.pixels + page.viewportDimension / 2)
            .clamp(0, page.maxScrollExtent));
        await t.pump();
        await settle(t);
        down.add((page.pixels, _seen(t)));
      }
      for (final (at, was) in down.reversed.skip(1)) {
        page.jumpTo(at);
        await t.pump();
        final lost = _lost(was, _seen(t));
        if (lost.isEmpty) continue;
        moved.add('$path: ${lost.join('، ')}');
        break;
      }
    }
    expect(moved, isEmpty, reason: moved.join('\n'));
    await closeApp(t);
  }

  bool ofParents(String page) => page.startsWith('/parent');
  List<String> parents(int child) => [
        ...screensForAll(child).where(ofParents),
        '/parent/report/${child + 1}',
      ];
  List<String> others(int child) =>
      screensForAll(child).where((p) => !ofParents(p)).toList();

  // صفحة البداية تنتقل وحدها إلى غيرها، والبالونات تصعد وحدها، وحركة الترحيب
  // طويلة ولا تنتظر شيئًا. والرئيسية تسبق تحيتها بطاقاتها، ولها اختبارها.
  const own = {'/', '/balloons', '/welcome', '/home'};

  for (final (who, age, pages) in [
    for (final age in [3, 6, 9, 13])
      ('at age $age', age, (int _) => screensForAge(age)),
    ("the parents' pages:", 9, parents),
    ('the other pages:', 9, others),
  ]) {
    testWidgets(
        '$who a page comes whole, whatever comes late',
        (t) => comesOnce(t, age,
            (child) => pages(child).where((p) => !own.contains(p)).toList()),
        timeout: const Timeout(Duration(minutes: 3)));
    testWidgets('$who the way back up finds everything in its place',
        (t) => staysPut(t, age, pages),
        timeout: const Timeout(Duration(minutes: 3)));
  }

  /// يلمس الطفل [button] فتأتي صفحة فيها [what]، وتبقى كما رآها أول مرة حين
  /// يصل كل شيء، ومنه [saved].
  Future<void> comesWhole(WidgetTester t, String button, String what,
      ProviderBase<Object?> saved) async {
    work.again.clear();
    await t.tap(key(button));
    await _look(t);
    await _arrives(t, () => key(what).evaluate().isNotEmpty);
    final first = await _look(t);
    expect(key(what), findsOneWidget);
    await until(t, () => work.again.contains(saved));
    await settle(t);
    final last = _seen(t);
    expect(_lost(first, last), isEmpty);
    expect(_lost(last, first), isEmpty);
  }

  // أول درس، فمعه شارة جديدة.
  for (final (age, id) in [
    (3, 'bs_s010_t'),
    (6, 'a2_s008_f'),
    (9, 'n2_s052_f'),
    (13, 'm2_s002_f'),
  ]) {
    testWidgets('at age $age the stars and the new badge come at once',
        (t) async {
      await openApp(t, age, DateTime(2026, 12, 6, 12),
          shows: find.byType(HomeScreen), screen: const Size(360, 640));
      final lesson =
          (await t.runAsync(() => app.read(lessonProvider(id).future)))!;
      app.read(routerProvider).push('/lesson/$id');
      await settle(t);
      for (final (i, step) in lesson.steps.indexed) {
        if (step.type == StepType.reward) break;
        if (i > 0) await t.tap(key('next_button'));
        await settle(t);
        await t.ensureVisible(key('option_${step.answer}'));
        await t.pump();
        await t.tap(key('option_${step.answer}'));
        await settle(t);
      }
      await comesWhole(
          t, 'next_button', 'finish_button', selectedChildProvider);
      expect(find.textContaining('أول درس'), findsOneWidget);
      await closeApp(t);
    });
  }

  testWidgets('a save that never ends does not keep the stars', (t) async {
    await openApp(t, 6, DateTime(2026, 12, 6, 12),
        shows: find.byType(HomeScreen),
        also: [progressRepositoryProvider.overrideWithValue(_StuckSave())]);
    await playLesson(t, 'a2_s008_f');
    await closeApp(t);
  });

  testWidgets('a new reply is marked as soon as the page opens', (t) async {
    await open(t, 13, height: 4000);
    app.read(routerProvider).push('/ask');
    final first = await _look(t);
    expect(find.text('جديد'), findsWidgets);
    await settle(t);
    final last = _seen(t);
    expect(_lost(first, last), isEmpty);
    expect(_lost(last, first), isEmpty);
    await closeApp(t);
  });

  testWidgets('the last page of a story comes with the next story', (t) async {
    await openApp(t, 6, DateTime(2026, 12, 6, 12),
        shows: find.byType(HomeScreen), screen: const Size(360, 740));
    await goTo(t, '/who');
    await goTo(t, '/story/s_nuh');
    final story =
        (await t.runAsync(() => app.read(storyProvider('s_nuh').future)))!;
    for (var i = 1; i < story.scenes.length; i++) {
      await t.tap(key('story_next'));
      await settle(t);
    }
    await comesWhole(t, 'story_next', 'story_done', storyShelfProvider(child));
    expect(key('story_next_up'), findsOneWidget);
    await closeApp(t);
  });

  // ليلة جمعة في رمضان لطفل له شهور، وصباح عيد لطفل جديد: كل بطاقات الرئيسية.
  for (final (day, at, used) in [
    ('a Friday night of Ramadan', DateTime(2027, 2, 12, 20, 30), true),
    ('the morning of a feast', DateTime(2027, 3, 9, 9), false),
  ]) {
    for (final age in [3, 6, 9, 13]) {
      testWidgets('at age $age, on $day, the home comes once and whole',
          (t) async {
        await openApp(t, age, at,
            shows: find.byType(HomeScreen),
            first: used ? () => _months(age) : null);
        await goTo(t, '/who');
        rootBundle.clear();
        app.read(routerProvider).go('/home');
        final greeting = await _look(t);
        // رقم الردود على قفل ولي الأمر قد يسبق البطاقات.
        await _arrives(t, () => _lost(_seen(t), greeting).length > 1);
        final cards = await _look(t);
        await settle(t);
        final whole = _seen(t);
        expect(cards.length, greaterThan(greeting.length + 5));
        expect(_pushed(greeting, cards), isEmpty);
        expect(_lost(cards, whole), isEmpty);
        expect(_lost(whole, cards), isEmpty);
        expect(_unawaited(t), isEmpty);
        await closeApp(t);
      });
    }
  }
}
