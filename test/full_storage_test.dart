import 'dart:async';
import 'dart:io';

import 'package:buraq/core/widgets/lantern_note.dart';
import 'package:buraq/core/widgets/save_notice.dart';
import 'package:buraq/core/widgets/usage_tracker.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/hifz_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/report_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/coloring.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/domain/pin_tries.dart';
import 'package:buraq/domain/tadabbur.dart';
import 'package:buraq/features/boot/boot_screen.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/every_screen.dart';
import 'helpers/opened.dart';
import 'helpers/whole_app.dart';

/// هاتف امتلأت ذاكرته: يعرف الأهل أن شيئًا لا يُحفظ، ولا يضيع ما كتبه الطفل، ولا يقف
/// زر بلا سبب.
void main() {
  useWholeApp();
  setUpAll(loadAppFont);

  /// ما لم يُحفظ يصل خطؤه إلى من كتبه، وليس عند كل زر ما يفعله به: يكفي أنه قيل.
  void onAFullPhone(String name, Future<void> Function(WidgetTester t) body) =>
      testWidgets(name, (t) {
        final done = Completer<void>();
        runZonedGuarded(() async {
          await body(t);
          done.complete();
        }, (e, s) {
          if (e is! DatabaseException && !done.isCompleted) {
            done.completeError(e, s);
          }
        });
        return done.future;
      });

  final notice = key('save_notice');

  Future<void> open(WidgetTester t, int age, String path) async {
    await openApp(t, age, DateTime(2026, 12, 6, 10),
        shows: find.byType(HomeScreen));
    await goTo(t, path);
  }

  Future<void> type(WidgetTester t, String pin) async {
    for (final d in pin.split('')) {
      await t.tap(key('key_$d'));
      await t.pump();
    }
    await settle(t);
  }

  group('the parents', () {
    onAFullPhone('enter with their code after a wrong one', (t) async {
      await open(t, 9, '/parent');
      await type(t, '9999');
      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      storage = Storage.full;
      await type(t, '1234');
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
      storage = Storage.works;
      await closeApp(t);
    });

    onAFullPhone('hear why it does not open when it cannot be checked',
        (t) async {
      await open(t, 9, '/parent');
      storage = Storage.broken;
      await type(t, '1234');
      expect(find.text('تعذّرت قراءة الرمز، حاول مرة أخرى'), findsOneWidget);
      storage = Storage.works;
      await type(t, '1234');
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
      await closeApp(t);
    });

    onAFullPhone('are the only ones who do: wrong codes are still counted',
        (t) async {
      await open(t, 9, '/parent');
      storage = Storage.full;
      for (var i = 0; i < PinTries.inARow; i++) {
        await type(t, '999$i');
      }
      expect(find.textContaining('انتظر'), findsOneWidget);
      storage = Storage.works;
      await closeApp(t);
    });

    onAFullPhone('see that a switch did not move because nothing is kept',
        (t) async {
      await open(t, 9, '/parent/dashboard');
      storage = Storage.full;
      expect(notice, findsNothing);
      await sees(t, key('calm_switch'));
      await t.tap(key('calm_switch'));
      await settle(t);
      expect(notice, findsOneWidget);
      storage = Storage.works;
      await closeApp(t);
    });

    onAFullPhone('read in their dashboard that nothing is kept, until it is',
        (t) async {
      await open(t, 9, '/parent/dashboard');
      expect(key('no_room'), findsNothing);
      await goTo(t, '/home');
      storage = Storage.full;
      await goTo(t, '/parent/dashboard');
      expect(key('no_room'), findsOneWidget);
      expect(notice, findsNothing);
      // خرج ليفرغ قليلًا من هاتفه، وعاد.
      storage = Storage.works;
      await comeBack(t, DateTime(2026, 12, 6, 10));
      await settle(t);
      await type(t, '1234');
      expect(find.byType(ParentDashboardScreen), findsOneWidget);
      expect(key('no_room'), findsNothing);
      await closeApp(t);
    });

    onAFullPhone('can add their child once there is room', (t) async {
      await open(t, 9, '/home');
      app.read(childDraftProvider.notifier).state =
          const ChildDraft(nickname: 'هدى', birthYear: 2020, birthMonth: 3);
      await goTo(t, '/onboarding/band');
      storage = Storage.full;
      await t.tap(find.text('تأكيد'));
      await settle(t);
      expect(notice, findsOneWidget);
      expect(find.text('تأكيد'), findsOneWidget);
      storage = Storage.works;
      await t.tap(find.text('تأكيد'));
      await settle(t);
      final all = await t.runAsync(() => ChildRepository().all());
      expect([for (final c in all!) c.nickname], ['نجمة', 'هدى']);
      await closeApp(t);
    });

    onAFullPhone('do not lose what they wrote about a lesson', (t) async {
      await openApp(t, 9, DateTime(2026, 12, 6, 10),
          shows: find.byType(HomeScreen),
          first: () => ProgressRepository()
              .complete(childId: child, lessonId: 'n2_s052_f', stars: 3));
      await goTo(t, '/parent/report/$child');
      await t.ensureVisible(key('report_problem_0'));
      await t.tap(key('report_problem_0'));
      await settle(t);
      await t.enterText(key('report_note'), 'الصوت لا يطابق الكلام');
      storage = Storage.full;
      await t.tap(key('report_send'));
      await settle(t);
      expect(find.text('الصوت لا يطابق الكلام'), findsOneWidget);
      expect(find.textContaining('وصل البلاغ'), findsNothing);
      expect(notice.hitTestable(), findsOneWidget);
      storage = Storage.works;
      await t.tap(key('report_send'));
      await settle(t);
      expect(key('report_send'), findsNothing);
      final sent = await t.runAsync(() => ReportRepository().pending());
      expect([for (final r in sent!) r['note']], ['الصوت لا يطابق الكلام']);
      await closeApp(t);
    });

    test('keep their old code when the new one does not fit', () async {
      final settings = SettingsRepository();
      await settings.setPin('1234');
      storage = Storage.full;
      room = 1;
      await expectLater(
          settings.setPin('5678'), throwsA(isA<DatabaseException>()));
      storage = Storage.works;
      expect(await settings.verifyPin('1234'), isTrue);
    });

    test('leave nothing behind when they delete their account', () async {
      await SettingsRepository().write('goal_1', 'هدف طفل');
      storage = Storage.full;
      await AppDatabase.instance.wipe();
      storage = Storage.works;
      expect(await SettingsRepository().read('goal_1'), isNull);
    });
  });

  group('what a teen wrote', () {
    onAFullPhone('stays in the question box until it is sent', (t) async {
      await open(t, 13, '/ask');
      await t.enterText(key('ask_text'), 'لماذا نصوم؟');
      await t.pump();
      storage = Storage.full;
      await t.tap(key('ask_send'));
      await settle(t);
      expect(find.text('لماذا نصوم؟'), findsOneWidget);
      expect(find.textContaining('وصل سؤالك'), findsNothing);
      expect(notice, findsOneWidget);

      storage = Storage.works;
      await t.tap(key('ask_send'));
      await settle(t);
      expect(find.textContaining('وصل سؤالك'), findsOneWidget);
      final box = await t.runAsync(() => SettingsRepository()
          .read(QuestionBox.key(child))
          .then(QuestionBox.decode));
      expect([for (final q in box!.all) q.text], ['لماذا نصوم؟']);
      await closeApp(t);
    });

    onAFullPhone('stays in the notebook until it is kept', (t) async {
      await open(t, 13, '/tadabbur');
      await t.tap(key('tadabbur_add'));
      await settle(t);
      await t.tap(key('tadabbur_surah'));
      await settle(t);
      await t.tap(find.text('الأعلى').last);
      await settle(t);
      await t.enterText(key('tadabbur_understood'), 'فهمت أن الله واحد');
      await t.pump();
      storage = Storage.full;
      await t.tap(key('tadabbur_save'));
      await settle(t);
      expect(find.text('فهمت أن الله واحد'), findsOneWidget);
      expect(notice.hitTestable(), findsOneWidget);

      storage = Storage.works;
      await t.tap(key('tadabbur_save'));
      await settle(t);
      expect(key('tadabbur_save'), findsNothing);
      final kept = await t.runAsync(() => SettingsRepository()
          .read('tadabbur_$child')
          .then(TadabburNotebook.decode));
      expect(
          [for (final e in kept!.entries) e.understood], ['فهمت أن الله واحد']);
      await closeApp(t);
    });
  });

  group('a child', () {
    onAFullPhone('is told, and the lesson is kept if there is room again',
        (t) async {
      await open(t, 6, '/home');
      await playLesson(t, 'a2_ar_05', seen: (at) async {
        // امتلأ الهاتف والطفل في درسه، وأفرغ أبوه قليلًا منه قبل أن يغلق الدرس.
        final ended = at.contains('reward');
        expect(notice, ended ? findsOneWidget : findsNothing, reason: at);
        storage = ended ? Storage.works : Storage.full;
      });
      final done =
          await t.runAsync(() => ProgressRepository().completed(child));
      expect([for (final (id, _) in done!) id], ['a2_ar_05']);
      await closeApp(t);
    });

    onAFullPhone('hears nothing of it before something is lost', (t) async {
      await openApp(t, 9, DateTime(2026, 12, 6, 10),
          shows: find.byType(HomeScreen),
          first: () async => storage = Storage.full);
      expect(notice, findsNothing);
      // ما يتذكره التطبيق وحده، ككم يستمع قبل النوم.
      await goTo(t, '/listen');
      await t.tap(key('listen_45'));
      await settle(t);
      expect(notice, findsNothing);
      storage = Storage.works;
      await closeApp(t);
    });

    test('nor when the part of a surah they opened is not remembered',
        () async {
      final told = AppDatabase.instance.notSaved.value;
      storage = Storage.full;
      await expectLater(HifzRepository().openPart(1, 78, 1),
          throwsA(isA<DatabaseException>()));
      expect(AppDatabase.instance.notSaved.value, told);
    });

    onAFullPhone('who grew up is told so', (t) async {
      await openApp(t, 8, DateTime(2026, 12, 6, 10),
          shows: find.byType(HomeScreen), first: () async {
        await wasYounger(8);
        storage = Storage.full;
      });
      expect(key('graduation_continue'), findsOneWidget);
      expect(notice, findsNothing);
      storage = Storage.works;
      await closeApp(t);
    });

    testWidgets('has their time counted, and kept when there is room',
        (t) async {
      final repo = UsageRepository(),
          told = AppDatabase.instance.notSaved.value;
      await t.runAsync(() => AppDatabase.instance.close());
      final phone = ProviderContainer();
      addTearDown(phone.dispose);
      phone.read(selectedChildIdProvider.notifier).state = 7;
      await t.pumpWidget(UncontrolledProviderScope(
          container: phone,
          child: const UsageTracker(child: SizedBox.shrink())));
      int counted() => phone.read(todaySecondsProvider);
      Future<void> stay(int seconds) async {
        await t.pump(const Duration(seconds: 15));
        await until(t, () => counted() == seconds, step: 1);
        expect(counted(), seconds);
      }

      await stay(15);
      storage = Storage.full;
      await stay(30);
      await stay(45);
      expect(AppDatabase.instance.notSaved.value, told);
      storage = Storage.works;
      await stay(60);
      expect(await t.runAsync(() => repo.secondsOn(7, DateTime.now())), 60);
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() => AppDatabase.instance.close());
    });

    onAFullPhone('sees how a round of reading ended', (t) async {
      await open(t, 9, '/qaida/forms');
      storage = Storage.full;
      for (var i = 0; i < 40 && key('qaida_score').evaluate().isEmpty; i++) {
        if (key('qaida_next').evaluate().isEmpty) {
          await t.tap(key('qaida_option_0'));
        } else {
          await t.tap(key('qaida_next'));
        }
        await settle(t);
      }
      expect(key('qaida_score'), findsOneWidget);
      storage = Storage.works;
      await closeApp(t);
    });
  });

  group('the notice', () {
    Future<void> show(WidgetTester t) => t.pumpWidget(MaterialApp(
          home: const Scaffold(),
          builder: (_, page) => Directionality(
              textDirection: TextDirection.rtl,
              child: SaveNotice(child: page!)),
        ));

    /// يحاول أن يحفظ شيئًا ولا مكان له.
    Future<void> fails(WidgetTester t, {bool quietly = false}) async {
      storage = Storage.full;
      Object? why;
      Future<void> save() => SettingsRepository().write('a', 'b');
      unawaited((quietly ? AppDatabase.quietly(save) : save())
          .then<void>((_) => why = 'saved', onError: (Object e) => why = e));
      await until(t, () => why != null, step: 1);
      expect(why, isA<DatabaseException>());
    }

    testWidgets('goes by itself, and does not run after a child who paints',
        (t) async {
      await show(t);
      expect(notice, findsNothing);
      await fails(t);
      expect(notice, findsOneWidget);
      await t.pump(SaveNotice.stays);
      await t.pumpAndSettle();
      expect(notice, findsNothing);
      await fails(t);
      expect(notice, findsNothing);
      await t.pump(SaveNotice.rests);
      await fails(t);
      expect(notice, findsOneWidget);
      await t.pumpAndSettle();
      await t.tap(notice);
      await t.pumpAndSettle();
      expect(notice, findsNothing);
    });

    testWidgets('comes back later and later', (t) async {
      await show(t);
      for (var rest = SaveNotice.rests, i = 0; i < 3; i++, rest *= 2) {
        await fails(t);
        expect(find.text('لا يُحفظ شيء الآن'), findsOneWidget, reason: '$i');
        await t.pump(SaveNotice.stays);
        await t.pump(rest - SaveNotice.stays - const Duration(seconds: 1));
        await fails(t);
        expect(notice, findsNothing, reason: '$i');
        await t.pump(const Duration(seconds: 1));
      }
    });

    testWidgets('is not for what nobody did, like counting time', (t) async {
      await show(t);
      await fails(t, quietly: true);
      expect(notice, findsNothing);
    });
  });

  group('a phone that cannot be read', () {
    /// ما بقي من كلام قديم في وسط صفحة فارغة، بلا طريق منه.
    final bare = find.textContaining(RegExp('تعذّر (ال)?تحميل|حدث خطأ'));
    final endless = find.byWidgetPredicate(
        (w) => w is CircularProgressIndicator && w.value == null);

    for (final age in [3, 6, 9, 13]) {
      onAFullPhone('says so on every page at age $age, and opens when it can',
          (t) async {
        await open(t, age, '/home');
        final wrong = <String>[];
        for (final path in [
          ...screensForAge(age),
          if (age == 9) ...screensForAll(child)
        ]) {
          storage = Storage.broken;
          await goTo(t, path);
          if (endless.evaluate().isNotEmpty) wrong.add('$path تدور بلا نهاية');
          if (bare.evaluate().isNotEmpty) {
            wrong.add('$path: ${t.widget<Text>(bare.first).data}');
          }
          storage = Storage.works;
          final again = key('read_again');
          if (again.evaluate().isEmpty) continue;
          await t.tap(again.first);
          await t.pump(const Duration(seconds: 1));
          await settle(t);
          if (again.evaluate().isNotEmpty) wrong.add('$path لا تُفتح بعدها');
        }
        await closeApp(t);
        expect(wrong, isEmpty);
      });
    }

    onAFullPhone('never starts over on top of what the child made', (t) async {
      final before = const ColoringBook()
          .withPage('oasis', const PageFills(fills: {3: 1}))
          .encode();
      await openApp(t, 9, DateTime(2026, 12, 6, 10),
          shows: find.byType(HomeScreen),
          first: () =>
              SettingsRepository().write(ColoringBook.key(child), before));
      // كل صفحة تكتب فوق ما قرأته من صنع الطفل لا تفتح قبل أن تقرأه.
      for (final path in const [
        '/coloring/mosque',
        '/trace/0',
        '/garden',
        '/words',
        '/sentences',
        '/word-search',
        '/memory',
        '/balloons',
      ]) {
        storage = Storage.broken;
        await goTo(t, path);
        storage = Storage.works;
        expect(key('read_again'), findsOneWidget, reason: path);
        expect(find.byType(AppBar), findsOneWidget, reason: path);
      }
      await goTo(t, '/coloring/mosque');
      await t.tapAt(t.getCenter(key('coloring_canvas')));
      await settle(t);
      final after = ColoringBook.decode(await t.runAsync<String?>(
          () => SettingsRepository().read(ColoringBook.key(child))));
      expect(after.page('oasis').fills, isNotEmpty);
      expect(after.page('mosque').fills, isNotEmpty);
      await closeApp(t);
    });

    onAFullPhone('never shows the child his own work as if it were not there',
        (t) async {
      await open(t, 9, '/home');
      // لوحات بيضاء، وحروف بلا نجوم، ومراحل مقفلة، ودفتر يُكتب فيه ولا يُحفظ.
      for (final (path, empty) in const [
        ('/coloring', 'coloring_page_oasis'),
        ('/trace', 'trace_letter_0'),
        ('/qaida', 'qaida_stage_forms'),
        ('/tadabbur', 'tadabbur_add'),
      ]) {
        storage = Storage.broken;
        await goTo(t, path);
        storage = Storage.works;
        expect(key('read_again'), findsOneWidget, reason: path);
        expect(key(empty), findsNothing, reason: path);
        await t.tap(key('read_again'));
        await settle(t);
        expect(key(empty), findsOneWidget, reason: path);
      }
      await closeApp(t);
    });

    test('and nothing is saved behind its back', () {
      final writes = RegExp(
          r'\bdb\s*\.(insert|update|delete|execute|transaction|batch|raw(Insert|Update|Delete))\(');
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File ||
            !f.path.endsWith('.dart') ||
            f.path.endsWith('app_database.dart')) {
          continue;
        }
        final code = f.readAsStringSync();
        for (final write in writes.allMatches(code)) {
          // القاعدة التي يكتب فيها: أعطاها له الباب، أم فتحها بنفسه؟
          expect(
              code.lastIndexOf(
                  RegExp(r'save\(\(db\)|DatabaseExecutor db'), write.start),
              greaterThan(code.lastIndexOf('final db =', write.start)),
              reason: '${f.path}: ${write[0]} لا يمر من AppDatabase.save');
        }
      }
    });
  });

  testWidgets('an app that cannot begin says so, and begins when it can',
      (t) async {
    await openApp(t, 9, DateTime(2026, 12, 6, 10),
        shows: find.byType(HomeScreen),
        also: [
          accountProvider.overrideWith((ref) async {
            await ref.watch(settingsRepositoryProvider).hasPin();
            return const ParentAccount(
                method: SignInMethod.email, email: 'a@b.c');
          })
        ]);
    storage = Storage.broken;
    app.invalidate(accountProvider);
    await goTo(t, '/');
    expect(find.byType(BootScreen), findsOneWidget);
    expect(find.byType(LanternNote), findsOneWidget);
    expect(find.textContaining('ذاكرة الهاتف'), findsOneWidget);
    storage = Storage.works;
    await t.tap(key('read_again'));
    await until(t, () => find.byType(HomeScreen).evaluate().isNotEmpty);
    await closeApp(t);
  });
}
