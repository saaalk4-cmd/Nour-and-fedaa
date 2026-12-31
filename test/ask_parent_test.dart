import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/family_challenge.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/features/home/home_shared.dart';
import 'package:buraq/features/home/teen_home.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:buraq/features/parent/questions_screen.dart';
import 'package:buraq/features/teen/ask_parent_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/fake_pin.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> remove(String key) async => data.remove(key);
}

final _teen = Child(
    id: 5,
    nickname: 'نجمة',
    avatar: 'star',
    birthYear: DateTime.now().year - 13,
    birthMonth: 1);
final _small = Child(
    id: 6,
    nickname: 'قمر',
    avatar: 'moon',
    birthYear: DateTime.now().year - 6,
    birthMonth: 1);

void main() {
  final day = DateTime(2026, 12, 25, 18);
  QuestionBox asked(List<String> qs) =>
      qs.fold(const QuestionBox([]), (b, q) => b.ask(q, day));

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// الصفحة [home]، وما يُفتح منها كلمةٌ بعنوانه.
  Future<_MemSettings> open(WidgetTester t, Widget home,
      {QuestionBox box = const QuestionBox([]),
      _MemSettings? settings,
      Size size = const Size(400, 1600)}) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = settings ?? _MemSettings();
    if (settings == null) s.data['ask_5'] = box.encode();
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => home, routes: [
        for (final p in ['ask', 'parent', 'parent/questions/:id'])
          GoRoute(path: p, builder: (_, state) => Text('${state.uri}')),
      ]),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        selectedChildProvider.overrideWith((_) async => _teen),
        selectedChildIdProvider.overrideWith((_) => _teen.id),
        childrenProvider.overrideWith((_) async => [_teen, _small]),
        settingsRepositoryProvider.overrideWithValue(s),
        screenPinProvider.overrideWithValue(FakeScreenPin()),
        dueReviewProvider.overrideWith((_) async => const []),
        familyChallengeProvider.overrideWith(
            (_) async => const FamilyChallenge(done: 3, goal: 4, kids: 2)),
        todaySessionProvider.overrideWith((_) async => null),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    ));
    await settle(t);
    return s;
  }

  QuestionBox saved(_MemSettings s) => QuestionBox.decode(s.data['ask_5']);
  Finder at(String key) => find.byKey(Key(key));
  Finder inside(String key, String text) =>
      find.descendant(of: at(key), matching: find.text(text));

  group('the teen', () {
    testWidgets('asks, and the question waits', (t) async {
      final s = await open(t, const AskParentScreen());
      VoidCallback? send() => t.widget<FilledButton>(at('ask_send')).onPressed;
      expect(send(), isNull, reason: 'لا شيء ليُرسل');
      await t.enterText(at('ask_text'), '   ');
      await settle(t);
      expect(send(), isNull, reason: 'فراغ لا سؤال');
      await t.enterText(at('ask_text'), 'متى نسافر إلى جدتي؟');
      await settle(t);
      await t.tap(at('ask_send'));
      await settle(t);
      expect(saved(s).all.single.text, 'متى نسافر إلى جدتي؟');
      expect(inside('question_0', 'متى نسافر إلى جدتي؟'), findsOneWidget);
      expect(inside('question_0', 'ينتظر رد ولي أمرك'), findsOneWidget);
      expect(t.widget<TextField>(at('ask_text')).controller!.text, isEmpty);
      expect(
          find.textContaining('وصل سؤالك إلى لوحة ولي أمرك'), findsOneWidget);
    });

    testWidgets('sees a new reply marked, once', (t) async {
      final s = await open(t, const AskParentScreen(),
          box: asked(['الأول', 'الثاني', 'الثالث'])
              .reply(2, 'نسافر يوم الخميس')
              .talkedAbout(1));
      expect(inside('question_2', 'نسافر يوم الخميس'), findsOneWidget);
      expect(inside('question_2', 'جديد'), findsOneWidget);
      expect(inside('question_1', 'تكلّمتما عنه معًا'), findsOneWidget);
      expect(inside('question_1', 'جديد'), findsOneWidget);
      expect(inside('question_0', 'جديد'), findsNothing);
      expect(saved(s).news, 0, reason: 'رآها');
      await open(t, const AskParentScreen(), settings: s);
      expect(inside('question_2', 'نسافر يوم الخميس'), findsOneWidget);
      expect(find.text('جديد'), findsNothing);
    });

    testWidgets('takes a question back, after a second thought', (t) async {
      final s = await open(t, const AskParentScreen(),
          box: asked(['الأول', 'الثاني']));
      await t.tap(at('question_delete_0'));
      await settle(t);
      await t.tap(find.text('إلغاء'));
      await settle(t);
      expect(saved(s).all, hasLength(2));
      await t.tap(at('question_delete_0'));
      await settle(t);
      await t.tap(at('question_delete_ok'));
      await settle(t);
      expect(saved(s).all.single.text, 'الأول');
      expect(find.text('الثاني'), findsNothing);
    });

    testWidgets('reads words clear of the edges of the card', (t) async {
      await open(t, const AskParentScreen(), box: asked(['لماذا نصوم؟']));
      final card = t.getRect(find.byKey(const Key('question_0')));
      final words = t.getRect(find.text('لماذا نصوم؟'));
      expect(card.right - words.right, greaterThanOrEqualTo(16));
    });

    testWidgets('is told where to go when it cannot wait', (t) async {
      await open(t, const AskParentScreen());
      expect(at('ask_urgent'), findsOneWidget);
    });
  });

  group('the parent', () {
    testWidgets('writes a reply', (t) async {
      final s = await open(t, const QuestionsScreen(childId: 5),
          box: asked(['الأول', 'الثاني']));
      expect(find.text('أسئلة نجمة'), findsOneWidget);
      VoidCallback? send() =>
          t.widget<FilledButton>(at('reply_send_1')).onPressed;
      expect(send(), isNull);
      await t.enterText(at('reply_text_1'), 'نعم، بعد الغداء');
      await settle(t);
      await t.tap(at('reply_send_1'));
      await settle(t);
      expect(saved(s).all[1].reply, 'نعم، بعد الغداء');
      expect(saved(s).all[0].waiting, isTrue);
      expect(inside('question_1', 'نعم، بعد الغداء'), findsOneWidget);
      expect(at('reply_text_1'), findsNothing);
      expect(at('reply_text_0'), findsOneWidget);
    });

    testWidgets('corrects a reply', (t) async {
      final s = await open(t, const QuestionsScreen(childId: 5),
          box: asked(['الأول']).reply(0, 'نعم').seen());
      await t.tap(at('reply_edit_0'));
      await settle(t);
      expect(t.widget<TextField>(at('reply_text_0')).controller!.text, 'نعم');
      await t.enterText(at('reply_text_0'), 'لا');
      await settle(t);
      await t.tap(at('reply_send_0'));
      await settle(t);
      expect(saved(s).all.single.reply, 'لا');
      expect(saved(s).news, 1);
    });

    testWidgets('may talk about it instead', (t) async {
      final s = await open(t, const QuestionsScreen(childId: 5),
          box: asked(['الأول']));
      await t.tap(at('reply_talked_0'));
      await settle(t);
      expect(saved(s).all.single.talked, isTrue);
      expect(inside('question_0', 'تكلّمتما عنه معًا'), findsOneWidget);
      expect(at('reply_text_0'), findsNothing);
    });

    testWidgets('knows where questions come from when there are none',
        (t) async {
      await open(t, const QuestionsScreen(childId: 5));
      expect(at('questions_empty'), findsOneWidget);
    });

    testWidgets('finds them in the dashboard, for a teen only', (t) async {
      await open(t, const ParentDashboardScreen(),
          box: asked(['الأول', 'الثاني']).reply(0, 'نعم'),
          size: const Size(400, 3200));
      expect(inside('questions_5', 'أسئلة نجمة'), findsOneWidget);
      expect(inside('questions_5', 'سؤال واحد ينتظر ردك'), findsOneWidget);
      expect(at('questions_6'), findsNothing);
      await t.tap(at('questions_5'));
      await t.pumpAndSettle();
      expect(find.text('/parent/questions/5'), findsOneWidget);
    });
  });

  group('the teen home', () {
    Widget home() => TeenHome(child: _teen, enabled: const {});

    testWidgets('opens the page and says what is new', (t) async {
      await open(t, home(),
          box: asked(['الأول']).reply(0, 'نعم'), size: const Size(400, 3200));
      expect(inside('open_ask', 'اسأل ولي أمرك'), findsOneWidget);
      expect(inside('open_ask', 'وصلك رد جديد'), findsOneWidget);
      await t.tap(at('open_ask'));
      await t.pumpAndSettle();
      expect(find.text('/ask'), findsOneWidget);
    });

    testWidgets('marks the lock of the parent while a question waits',
        (t) async {
      String lock(WidgetTester t) => t
          .widget<IconButton>(find.descendant(
              of: find.byType(ParentLockButton),
              matching: find.byType(IconButton)))
          .tooltip!;
      await open(t, home(), box: asked(['الأول', 'الثاني']));
      expect(lock(t), 'لوحة ولي الأمر: سؤالان ينتظران ردك');
      expect(inside('lock_waiting', '2'), findsOneWidget);
      await open(t, home(), box: asked(['الأول']).reply(0, 'نعم'));
      expect(lock(t), 'لوحة ولي الأمر');
      expect(at('lock_waiting'), findsNothing);
    });
  });
}
