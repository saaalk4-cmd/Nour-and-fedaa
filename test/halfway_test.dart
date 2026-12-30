/// من خرج في نصف درس أو سورة أو قصة (سحبة بالخطأ، أو مكالمة، أو أغلق الهاتف التطبيق)
/// يكمل من مكانه في يومه، ولا يعيد ما فعله.
library;

import 'dart:async';

import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/save_notice.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/domain/halfway.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

final morning = DateTime(2026, 12, 6, 10);

/// قارئ يمضي إلى الآية التالية حين يطلب الاختبار.
class _Reciter implements QuranPlayer {
  final started = <List<String>>[];
  void Function(int)? _onAyah;
  Completer<void>? _over;
  var _at = 0;

  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) {
    started.add(urls);
    _onAyah = onAyah;
    _at = 0;
    onAyah?.call(0);
    return (_over = Completer()).future;
  }

  /// انتهت الآية: يتلو ما بعدها، أو تنتهي التلاوة.
  void next() =>
      ++_at < started.last.length ? _onAyah?.call(_at) : _over!.complete();

  /// انقطع الإنترنت.
  void cut() => _over!.complete();

  @override
  Future<void> stop() async {
    if (_over case final over? when !over.isCompleted) over.complete();
  }
}

/// راوٍ يُعرف ما قرأه.
class _Narrator implements LessonAudio {
  final read = <String>[];

  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) async => read.add(path);
  @override
  Future<void> stop() async {}
}

void main() {
  group('what is kept', () {
    final now = DateTime(2026, 12, 30, 17, 5);

    test('each thing has its own place, and it comes back whole', () {
      final kept = Halfway(now)
          .put('lesson/a', const Stop(3, mistakes: 2))
          .put('lesson/b', const Stop(0, ayah: 12))
          .put('story/s', const Stop(4, done: true));
      final back =
          Halfway.decode(kept.encode(), now.add(const Duration(hours: 5)));
      final a = back.of('lesson/a')!, b = back.of('lesson/b')!;
      expect((a.step, a.mistakes, a.ayah, a.done), (3, 2, 0, false));
      expect((b.step, b.mistakes, b.ayah, b.done), (0, 0, 12, false));
      expect(back.of('story/s')!.done, isTrue);
      expect(back.of('lesson/c'), isNull);
    });

    test('what was finished has no place', () {
      final kept = Halfway(now).put('lesson/a', const Stop(3));
      expect(kept.put('lesson/a', null).of('lesson/a'), isNull);
      expect(kept.of('lesson/a'), isNotNull);
    });

    test('a new day starts everything from its beginning', () {
      final kept = Halfway(now).put('lesson/a', const Stop(3));
      expect(
          Halfway.decode(kept.encode(), DateTime(2026, 12, 31, 0, 1))
              .of('lesson/a'),
          isNull);
    });

    test('what cannot be read is no place at all', () {
      for (final raw in [
        null,
        '',
        'x',
        '[]',
        '{"d":"2026-12-30"}',
        '{"d":"2026-12-30","at":[1]}',
        '{"d":"2026-12-30","at":{"lesson/a":{"s":"3"}}}',
        '{"d":"2026-12-30","at":{"lesson/a":{"s":-1}}}',
        '{"d":7,"at":{"lesson/a":{"s":3}}}',
      ]) {
        expect(Halfway.decode(raw, now).of('lesson/a'), isNull, reason: raw);
      }
    });
  });

  useWholeApp();

  /// أين هو في الدرس: 0 أوله و1 نجومه.
  double at(WidgetTester t) =>
      t.widget<GlossyBar>(key('lesson_progress')).value;

  /// سحبة من طرف الشاشة، أو زر الرجوع.
  Future<void> leaves(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(LessonScreen), findsNothing);
  }

  Future<void> opens(WidgetTester t, String path) async {
    app.read(routerProvider).push(path);
    await settle(t);
  }

  testWidgets('a lesson left halfway goes on from there, with its mistakes',
      (t) async {
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    // أربعة أسئلة ثم النجوم. يخطئ في كل سؤال مرة ما دام ينظر أحد.
    await playLesson(t, 'ny_ar_01', upTo: 2, seen: (_) async {});
    expect(at(t), 0.5);
    await leaves(t);

    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0.5);
    await leaves(t);
    await playLesson(t, 'ny_ar_01', from: 2);
    final saved = await t.runAsync(() async =>
        (await AppDatabase.instance.database)
            .query('progress', columns: ['mistakes']));
    expect(saved!.single['mistakes'], 2);

    // وما اكتمل يُفتح من أوله.
    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0);
    expect(key('from_the_start'), findsNothing);
    await closeApp(t);
  });

  testWidgets('he may start it again, and the review has its own place',
      (t) async {
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    await playLesson(t, 'ny_ar_01', upTo: 3);
    expect(key('from_the_start'), findsNothing);
    await leaves(t);

    await opens(t, '/lesson/ny_ar_01?review=1');
    expect(at(t), 0);
    await leaves(t);

    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0.75);
    await t.tap(key('from_the_start'));
    await settle(t);
    expect(at(t), 0);
    expect(key('from_the_start'), findsNothing);
    // وبعد أن بدأه من جديد لا يعود إلى مكانه القديم.
    await leaves(t);
    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0);
    await closeApp(t);
  });

  testWidgets('a question he answered is still answered', (t) async {
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    await opens(t, '/lesson/ny_ar_01');
    final step =
        (await t.runAsync(() => app.read(lessonProvider('ny_ar_01').future)))!
            .steps
            .first;
    await t.tap(key('option_${step.answer}'));
    await settle(t);
    await leaves(t);
    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0);
    expect(key('well_done'), findsOneWidget);
    await t.tap(key('next_button'));
    await settle(t);
    expect(at(t), 0.25);
    // مضى بعد مكانه، فلا داعي للسؤال عن البداية.
    expect(key('from_the_start'), findsNothing);
    await closeApp(t);
  });

  testWidgets('he may come back before the page has closed', (t) async {
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    await playLesson(t, 'ny_ar_01', upTo: 2);
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // الدرس الأول ما زال يخرج من الشاشة.
    expect(find.byType(LessonScreen), findsOneWidget);
    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0.5);
    await closeApp(t);
  });

  testWidgets('a new day starts the lesson from its beginning', (t) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await openApp(t, 9, morning,
        shows: find.byType(HomeScreen),
        first: () => app.read(settingsRepositoryProvider).write(
            Halfway.key(child),
            Halfway(yesterday)
                .put(Halfway.lesson('ny_ar_01'), const Stop(2))
                .encode()));
    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0);
    await closeApp(t);
  });

  testWidgets('a full phone keeps no place, and the lesson goes on in peace',
      (t) async {
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    storage = Storage.full;
    await playLesson(t, 'ny_ar_01', upTo: 2);
    expect(at(t), 0.5);
    expect(find.text(SaveNotice.title), findsNothing);
    await leaves(t);
    storage = Storage.works;
    await opens(t, '/lesson/ny_ar_01');
    expect(at(t), 0);
    await closeApp(t);
  });

  group('a surah', () {
    late _Reciter reciter;
    final play = key('surah_play'), next = key('next_button');

    /// تُفتح السورة لطفل في التاسعة: بسملة وأربع آيات.
    Future<void> openIt(WidgetTester t) async {
      reciter = _Reciter();
      await openApp(t, 9, morning,
          shows: find.byType(HomeScreen),
          also: [quranPlayerProvider.overrideWithValue(reciter)]);
      await opens(t, '/lesson/ny_s001_q');
    }

    Future<void> hears(WidgetTester t, int ayahs) async {
      for (var i = 0; i < ayahs; i++) {
        reciter.next();
        await settle(t);
      }
    }

    testWidgets('goes on from the ayah it stopped at', (t) async {
      await openIt(t);
      await t.tap(play);
      await settle(t);
      await hears(t, 3);
      await leaves(t);

      await opens(t, '/lesson/ny_s001_q');
      expect(next, findsNothing);
      await t.tap(play);
      await settle(t);
      final [all, rest] = reciter.started;
      expect(all, hasLength(5));
      expect(rest, all.sublist(3));

      // ومن سمعها إلى آخرها ثم خرج قبل «التالي» لا يسمعها كلها من جديد.
      await hears(t, 2);
      expect(next, findsOneWidget);
      await leaves(t);
      await opens(t, '/lesson/ny_s001_q');
      expect(next, findsOneWidget);
      await t.tap(play);
      await settle(t);
      expect(reciter.started.last, all);
      await closeApp(t);
    });

    testWidgets('starts again when he asks', (t) async {
      await openIt(t);
      await t.tap(play);
      await settle(t);
      await hears(t, 2);
      await leaves(t);
      await opens(t, '/lesson/ny_s001_q');
      await t.tap(key('from_the_start'));
      await settle(t);
      await t.tap(play);
      await settle(t);
      expect(reciter.started.last, reciter.started.first);
      await closeApp(t);
    });

    testWidgets('goes on from the ayah that was cut', (t) async {
      await openIt(t);
      await t.tap(play);
      await settle(t);
      await hears(t, 2);
      reciter.cut();
      await settle(t);
      // لا يُحبس الطفل على درس بلا إنترنت.
      expect(next, findsOneWidget);
      await t.tap(play);
      await settle(t);
      expect(reciter.started.last, reciter.started.first.sublist(2));
      await closeApp(t);
    });
  });

  group('a story', () {
    String page(WidgetTester t) => t.widget<Text>(key('story_counter')).data!;

    Future<void> turns(WidgetTester t, int pages) async {
      for (var i = 0; i < pages; i++) {
        await t.tap(key('story_next'));
        await settle(t);
      }
    }

    Future<void> closes(WidgetTester t) async {
      await t.binding.handlePopRoute();
      await settle(t);
      expect(key('story_pages'), findsNothing);
    }

    testWidgets('left halfway opens on its page', (t) async {
      await openApp(t, 9, morning, shows: find.byType(HomeScreen));
      // أربعة مشاهد وصفحة النهاية.
      await opens(t, '/story/s_dove_ant');
      expect(page(t), '1 من 5');
      expect(key('from_the_start'), findsNothing);
      await turns(t, 2);
      expect(page(t), '3 من 5');
      await closes(t);

      await opens(t, '/story/s_dove_ant');
      expect(page(t), '3 من 5');
      expect(key('story_text_2').hitTestable(), findsOneWidget);
      await turns(t, 2);
      expect(page(t), '5 من 5');
      await closes(t);
      // وصل إلى نهايتها، فيقرؤها من أولها إن عاد إليها.
      await opens(t, '/story/s_dove_ant');
      expect(page(t), '1 من 5');
      await closeApp(t);
    });

    testWidgets('starts again when he asks', (t) async {
      await openApp(t, 9, morning, shows: find.byType(HomeScreen));
      await opens(t, '/story/s_dove_ant');
      await turns(t, 3);
      await closes(t);
      await opens(t, '/story/s_dove_ant');
      expect(page(t), '4 من 5');
      await t.tap(key('from_the_start'));
      await settle(t);
      expect(page(t), '1 من 5');
      expect(key('story_text_0').hitTestable(), findsOneWidget);
      expect(key('from_the_start'), findsNothing);
      await closes(t);
      await opens(t, '/story/s_dove_ant');
      expect(page(t), '1 من 5');
      await closeApp(t);
    });

    testWidgets('read to the young goes on with the narrator', (t) async {
      final narrator = _Narrator();
      await openApp(t, 6, morning,
          shows: find.byType(HomeScreen),
          also: [lessonAudioProvider.overrideWithValue(narrator)]);
      await opens(t, '/story/s_dove_ant');
      await turns(t, 1);
      final [first, second] = narrator.read;
      expect(second, isNot(first));
      await closes(t);
      await opens(t, '/story/s_dove_ant');
      expect(page(t), '2 من 5');
      // يبدأ الراوي بهذه الصفحة، لا بأول القصة.
      expect(narrator.read, [first, second, second]);
      await closeApp(t);
    });
  });
}
