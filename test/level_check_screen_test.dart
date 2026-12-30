import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/more_below.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/placement_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/level_check.dart';
import 'package:buraq/features/hifz/lantern.dart';
import 'package:buraq/features/lesson/choose_step.dart';
import 'package:buraq/features/onboarding/level_check_screen.dart';
import 'package:buraq/features/onboarding/onboarding_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/app_font.dart';
import 'helpers/emoji_finder.dart';
import 'helpers/large_text.dart';

/// شاشة «اختبار المستوى» من أولها إلى الحفظ، بالأسئلة نفسها التي في التطبيق.

/// راوٍ وهمي: الاختبار يحرّك موضع الصوت وينهي المقطع بنفسه.
class _Narrator implements LessonAudio, AudioProgress {
  final played = <String>[];
  int stops = 0;
  final _pos = StreamController<Duration>.broadcast(sync: true);
  Completer<void>? _clip;

  @override
  Stream<Duration> get position => _pos.stream;

  void at(int ms) => _pos.add(Duration(milliseconds: ms));

  @override
  Future<void> play(Lesson lesson) async {}

  @override
  Future<void> playAsset(String path) {
    played.add(path);
    return (_clip = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (_clip case final c? when !c.isCompleted) c.complete();
  }
}

/// الاختبارات الحقيقية، والنتائج في الذاكرة.
class _Placements extends PlacementRepository {
  _Placements({this.before = const Placement(), this.broken = false});

  static final checks = <AgeBand, LevelCheck?>{};

  final Placement before;
  final bool broken;
  final saved = <(int, Placement)>[];

  @override
  Future<LevelCheck?> checkFor(AgeBand band) async => checks[band];

  @override
  Future<Placement> of(int childId) async => before;

  @override
  Future<void> save(int childId, Placement result) async {
    if (broken) throw StateError('القرص ممتلئ');
    saved.add((childId, result));
  }
}

const _child = 7;
const _phone = Size(360, 728);

typedef _Opened = ({_Placements placements, _Narrator voice, GoRouter router});

/// يفتح الاختبار لطفل عمره [age]. [retake]: من تقرير ولي الأمر لا من التسجيل.
Future<_Opened> _open(
  WidgetTester t, {
  int age = 6,
  bool retake = false,
  Size size = _phone,
  double font = 1,
  _Placements? placements,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  final repo = placements ?? _Placements();
  final voice = _Narrator();
  Widget page(String name) => Scaffold(body: Text(name));
  final router = GoRouter(
    initialLocation: retake ? '/report' : '/check',
    routes: [
      GoRoute(
        path: '/check',
        builder: (_, s) =>
            LevelCheckScreen(returnTo: s.uri.queryParameters['return']),
      ),
      GoRoute(path: '/report', builder: (_, __) => page('التقرير')),
      GoRoute(path: '/dashboard', builder: (_, __) => page('اللوحة')),
      GoRoute(path: '/onboarding/ready', builder: (_, __) => page('جاهز')),
    ],
  );
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      placementRepositoryProvider.overrideWithValue(repo),
      lessonAudioProvider.overrideWithValue(voice),
      selectedChildIdProvider.overrideWith((_) => _child),
      selectedChildProvider.overrideWith((_) async => Child(
          id: _child,
          nickname: 'نجمة',
          avatar: 'star',
          birthYear: DateTime.now().year - age,
          birthMonth: 1)),
    ],
    child: MaterialApp.router(
      theme: AppTheme.light(),
      builder: (c, page) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(font)),
        child: Directionality(textDirection: TextDirection.rtl, child: page!),
      ),
      routerConfig: router,
    ),
  ));
  await t.pumpAndSettle();
  if (retake) {
    unawaited(router.push('/check?return=/dashboard'));
    await t.pumpAndSettle();
  }
  return (placements: repo, voice: voice, router: router);
}

LevelCheck _check(int age) => _Placements.checks[bandForAge(age)]!;

Finder _lantern(int surah) => find.byKey(Key('know_$surah'));

bool _lit(WidgetTester t, int surah) =>
    t
        .widget<SurahLantern>(find.descendant(
            of: _lantern(surah), matching: find.byType(SurahLantern)))
        .glow ==
    1;

final _next = find.byKey(const Key('surahs_next'));
final _skip = find.byKey(const Key('skip_question'));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pumpAndSettle();
  await t.pump(const Duration(milliseconds: 500));
}

/// السؤال المعروض (فهرسه في اختبار الفئة)، أو null إن انتهت الأسئلة.
int? _shown(WidgetTester t, int age) {
  final f = find.byType(ChooseStepView);
  if (f.evaluate().isEmpty) return null;
  final step = t.widget<ChooseStepView>(f).step;
  return _check(age).questions.indexWhere((q) => identical(q.step, step));
}

/// يجيب السؤال المعروض: صوابًا، أو خطأ، أو «لا أعرف» (null).
Future<void> _answer(WidgetTester t, int age, bool? right) async {
  final step = _check(age).questions[_shown(t, age)!].step;
  final i = right == true ? step.answer : (step.answer + 1) % 3;
  await _tap(t, right == null ? _skip : find.byKey(Key('option_$i')));
}

/// يجيب كل ما يُسأل عنه، والسؤال رقم i جوابه [way] (انظر [_answer])، ويعيد ما
/// سُئل. [before] قبل كل جواب.
Future<List<int>> _all(WidgetTester t, int age, bool? Function(int i) way,
    {void Function(int i)? before}) async {
  final asked = <int>[];
  for (var i = _shown(t, age); i != null; i = _shown(t, age)) {
    asked.add(i);
    expect(asked, hasLength(lessThanOrEqualTo(_check(age).questions.length)),
        reason: 'لا ينتهي');
    before?.call(i);
    await _answer(t, age, way(i));
  }
  return asked;
}

String _track(int age, int i) => _check(age).questions[i].track;

double _bar(WidgetTester t) =>
    t.widget<GlossyBar>(find.byKey(const Key('check_progress'))).value;

/// الكلمة الملوّنة الآن في السؤال، أو null.
String? _word(WidgetTester t) {
  final text = t.widget<Text>(find
      .descendant(
          of: find.byKey(const Key('question_text')),
          matching: find.byType(Text))
      .first);
  for (final c in (text.textSpan as TextSpan?)?.children ?? const []) {
    if (c is TextSpan && c.style?.backgroundColor != null) return c.text;
  }
  return null;
}

/// العنصر كله على الشاشة، ويصل إليه إصبع الطفل من غير تمرير.
bool _reachable(WidgetTester t, Finder f, Size screen) {
  final r = t.getRect(f);
  return r.top >= 0 &&
      r.left >= -1 &&
      r.right <= screen.width + 1 &&
      r.bottom <= screen.height &&
      f.hitTestable().evaluate().isNotEmpty;
}

List<String> _cut(WidgetTester t) => [
      for (final p in t.allRenderObjects.whereType<RenderParagraph>())
        if (p.didExceedMaxLines) p.text.toPlainText(),
    ];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFont();
    for (final band in AgeBand.values) {
      _Placements.checks[band] = await PlacementRepository().checkFor(band);
    }
  });

  group('the surahs page', () {
    testWidgets('a lantern for every surah lights and goes out by touch',
        (t) async {
      for (final age in [6, 9, 13]) {
        await _open(t, age: age);
        final surahs = [for (final l in _check(age).surahs) l.surahs.single];
        expect(surahs, hasLength(greaterThan(5)));
        for (final s in surahs) {
          expect(_lantern(s), findsOneWidget, reason: 'سورة $s');
          expect(_lit(t, s), isFalse, reason: 'سورة $s');
        }
        await _tap(t, _lantern(surahs[1]));
        expect([
          for (final s in surahs)
            if (_lit(t, s)) s
        ], [
          surahs[1]
        ]);
        await _tap(t, _lantern(surahs[1]));
        expect(_lit(t, surahs[1]), isFalse);
      }
    });

    testWidgets('the button says what the child chose', (t) async {
      await _open(t);
      String label() => t.widget<GoldButton>(_next).label;
      final first = _check(6).surahs.first.surahs.single;
      expect(label(), 'لا أحفظ أيًّا منها بعد');
      await _tap(t, _lantern(first));
      expect(label(), 'التالي');
      await _tap(t, _lantern(first));
      expect(label(), 'لا أحفظ أيًّا منها بعد');
    });

    testWidgets('a retake starts from the surahs known before', (t) async {
      final surahs = [for (final l in _check(6).surahs) l.surahs.single];
      final o = await _open(t,
          retake: true,
          placements: _Placements(
              before: Placement(
                  band: AgeBand.atfal, surahs: {surahs[0], surahs[2]})));
      expect([
        for (final s in surahs)
          if (_lit(t, s)) s
      ], [
        surahs[0],
        surahs[2]
      ]);
      expect(t.widget<GoldButton>(_next).label, 'التالي');
      // نسي الثالثة: تُطفأ، ولا تبقى في النتيجة.
      await _tap(t, _lantern(surahs[2]));
      await _tap(t, _next);
      await _all(t, 6, (_) => null);
      expect(o.placements.saved.single.$2.surahs, {surahs[0]});
    });

    testWidgets('a screen reader hears each surah and whether it is chosen',
        (t) async {
      final handle = t.ensureSemantics();
      await _open(t);
      final l = _check(6).surahs.first;
      final node = find.bySemanticsLabel('سورة ${l.title}');
      SemanticsData data() => t.getSemantics(node).getSemanticsData();
      expect(node, findsOneWidget);
      expect(data().hasAction(SemanticsAction.tap), isTrue);
      expect(data().flagsCollection.isChecked, CheckedState.isFalse);
      await _tap(t, _lantern(l.surahs.single));
      expect(data().flagsCollection.isChecked, CheckedState.isTrue);
      handle.dispose();
    });
  });

  group('the questions', () {
    testWidgets('are read aloud to the youngest, word by word', (t) async {
      final o = await _open(t);
      expect(o.voice.played, isEmpty, reason: 'لا سؤال بعد');
      await t.tap(_next);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      final step = _check(6).questions.first.step;
      expect(o.voice.played, [step.audio]);
      final marks = step.audioMarks!;
      o.voice.at(marks[1] + 10);
      await t.pump();
      expect(_word(t), step.question!.split(' ')[1]);
      // الصوت وصل إلى أول اختيار: يتوهّج.
      o.voice.at(marks[step.leadWords] + 10);
      await t.pump(const Duration(milliseconds: 200));
      expect(_word(t), isNull);
      expect(
          t.widget<AnimatedScale>(find.byKey(const Key('option_glow_0'))).scale,
          greaterThan(1));

      // أجاب قبل أن يكمل الصوت: يسكت، ويُقرأ السؤال التالي.
      await t.tap(find.byKey(const Key('option_0')));
      await t.pump();
      expect(o.voice.stops, 1);
      await t.pump(const Duration(milliseconds: 500));
      expect(o.voice.played, [step.audio, _check(6).questions[1].step.audio]);

      // خرج والصوت يقرأ: لا يكمل في الصفحة التالية.
      o.router.go('/report');
      await t.pumpAndSettle();
      expect(o.voice.stops, 2);
    });

    testWidgets('wait for the speaker button from age 8', (t) async {
      for (final age in [9, 13]) {
        final o = await _open(t, age: age);
        await _tap(t, _next);
        expect(o.voice.played, isEmpty, reason: 'عمر $age');
        await _tap(t, find.byKey(const Key('question_audio')));
        expect(o.voice.played, [_check(age).questions.first.step.audio]);
      }
    });

    testWidgets('never say right or wrong', (t) async {
      for (final right in [true, false]) {
        await _open(t);
        await _tap(t, _next);
        final step = _check(6).questions.first.step;
        final i = right ? step.answer : (step.answer + 1) % 3;
        await t.tap(find.byKey(Key('option_$i')));
        // كل لحظة من الانتقال إلى السؤال التالي.
        for (var ms = 0; ms < 1000; ms += 50) {
          await t.pump(const Duration(milliseconds: 50));
          for (final v in t.widgetList<ChooseStepView>(
              find.byType(ChooseStepView, skipOffstage: false))) {
            expect(v.solved, isFalse);
            expect(v.wrong, isEmpty);
            expect(v.below, isNull);
          }
        }
        expect(find.byIcon(Icons.check_rounded), findsNothing);
        expect(_shown(t, 6), 1);
      }
    });

    testWidgets('stop in a subject at its first miss, and go on in the others',
        (t) async {
      for (final right in [false, null]) {
        await _open(t);
        await _tap(t, _next);
        final first = _track(6, 0);
        final asked =
            await _all(t, 6, (i) => _track(6, i) == first ? right : true);
        // أول أسئلة المسار الأول وحده، ثم كل ما في غيره.
        final all = [for (var i = 0; i < _check(6).questions.length; i++) i];
        expect(asked, [
          for (final i in all)
            if (i == 0 || _track(6, i) != first) i
        ]);
        expect(asked.length, lessThan(all.length));
      }
    });

    testWidgets('a fast second tap does not answer the next one', (t) async {
      await _open(t);
      await _tap(t, _next);
      final spot = t.getCenter(find.byKey(const Key('option_0')));
      for (var i = 0; i < 4; i++) {
        await t.tapAt(spot);
        await t.pump(const Duration(milliseconds: 90));
      }
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 500));
      expect(_shown(t, 6), 1);
      // وبعد لحظة تُحسب لمسته.
      await _tap(t, _skip);
      expect(_shown(t, 6), 2);
    });

    testWidgets('take the room a lesson keeps for its answer', (t) async {
      final step = _check(6).questions[1].step;
      expect(step.prompt, isNotNull);
      Future<double> picture({Widget? below}) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(360, 500);
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ChooseStepView(
                key: UniqueKey(),
                step: step,
                onPick: (_, __, ___) {},
                onListen: () {},
                below: below),
          ),
        ));
        await t.pumpAndSettle();
        return t.getSize(find.byKey(const Key('choose_prompt'))).height;
      }

      expect(
          await picture(), greaterThan(await picture(below: const SizedBox())));
    });

    testWidgets('the bar only moves forward', (t) async {
      for (final way in <bool? Function(int)>[
        (_) => true,
        (_) => null,
        (i) => i.isEven,
        (i) => i > 3,
      ]) {
        await _open(t);
        final seen = [_bar(t)];
        expect(seen.single, 0);
        await _tap(t, _next);
        await _all(t, 6, way, before: (_) => seen.add(_bar(t)));
        for (var i = 1; i < seen.length; i++) {
          expect(seen[i], greaterThan(seen[i - 1]), reason: '$seen');
          expect(seen[i], lessThan(1), reason: '$seen');
        }
      }
    });
  });

  group('the end', () {
    testWidgets('saves where the child starts, then goes on', (t) async {
      final o = await _open(t);
      final surahs = [for (final l in _check(6).surahs) l.surahs.single];
      await _tap(t, _lantern(surahs[0]));
      await _tap(t, _next);
      // كل العربية والعقيدة، ولا شيء من الصلاة.
      await _all(t, 6, (i) => _track(6, i) != 'salah',
          before: (_) => expect(o.placements.saved, isEmpty));
      final (child, result) = o.placements.saved.single;
      expect(child, _child);
      expect(result.band, AgeBand.atfal);
      expect(result.surahs, {surahs[0]});
      expect(result.levels,
          {'maa_la_yasa': 2, 'arabic': 3, 'salah': 1, 'quran': 1});
      expect(find.text('جاهز'), findsOneWidget);
    });

    testWidgets('a retake returns to the parent page', (t) async {
      final o = await _open(t, age: 9, retake: true);
      await _tap(t, _next);
      await _all(t, 9, (_) => true);
      expect(o.placements.saved.single.$2.levels['arabic'], 3);
      expect(find.text('اللوحة'), findsOneWidget);
    });

    testWidgets('a full disk does not trap the child', (t) async {
      final o = await _open(t, age: 9, placements: _Placements(broken: true));
      await _tap(t, _next);
      await _all(t, 9, (_) => null);
      expect(o.placements.saved, isEmpty);
      expect(find.text('جاهز'), findsOneWidget);
    });

    testWidgets('only a retake can be left, and leaving changes nothing',
        (t) async {
      final leave = find.byKey(const Key('leave_check'));
      await _open(t);
      expect(leave, findsNothing);
      await _tap(t, _next);
      expect(leave, findsNothing);

      final o = await _open(t, retake: true);
      await _tap(t, leave);
      expect(find.text('التقرير'), findsOneWidget);
      unawaited(o.router.push('/check?return=/dashboard'));
      await t.pumpAndSettle();
      await _tap(t, _next);
      await _answer(t, 6, true);
      await _tap(t, leave);
      expect(find.text('التقرير'), findsOneWidget);
      expect(o.placements.saved, isEmpty);
    });

    testWidgets('an age without a test starts from the beginning', (t) async {
      final o = await _open(t, age: 3);
      expect(find.text('سنبدأ من البداية'), findsOneWidget);
      expect(findEmoji('🌱'), findsOneWidget);
      await _tap(t, find.text('متابعة'));
      expect(find.text('جاهز'), findsOneWidget);
      expect(o.placements.saved, isEmpty);
    });
  });

  testWidgets('the names of the surahs grow with the text', (t) async {
    final name = find.text(_check(9).surahs.first.title);
    await _open(t, age: 9);
    final usual = t.getRect(name).height;
    await _open(t, age: 9, font: 2);
    expect(t.getRect(name).height, greaterThan(usual * 1.5));
  });

  // ما يبقى للتطبيق بعد شريطي النظام.
  for (final (name, size, font) in [
    ('smallest phone', const Size(360, 592), 1.0),
    ('narrow old phone', const Size(320, 568), 1.0),
    ('small phone, large text', const Size(360, 592), 1.3),
    ('usual phone, largest text', _phone, 2.0),
    ('narrow old phone, largest text', const Size(320, 568), 2.0),
    ('tablet', const Size(800, 1232), 1.0),
    ('sideways tablet', const Size(1280, 752), 1.0),
  ]) {
    testWidgets('$name: the whole test is on the screen', (t) async {
      for (final age in [6, 9, 13]) {
        await _open(t, age: age, size: size, font: font);
        final why = '$name، عمر $age';
        expect(t.takeException(), isNull, reason: why);
        expect(_cut(t), isEmpty, reason: why);
        expect(spoiledText(t), isEmpty, reason: why);
        expect(_reachable(t, _next, size), isTrue, reason: why);
        final hidden = [
          for (final l in _check(age).surahs)
            if (!_reachable(t, _lantern(l.surahs.single), size)) l.title
        ];
        final more = find.byKey(const Key('more_below'));
        // خط الجهاز الكبير جدًا قد يُنزل سورًا، وعليها سهم.
        if (hidden.isNotEmpty) {
          expect(font, 2.0, reason: '$why: $hidden');
          expect(more, findsOneWidget, reason: why);
        } else {
          expect(more, findsNothing, reason: why);
        }

        await _tap(t, _next);
        await _all(t, age, (_) => true, before: (i) {
          final step = _check(age).questions[i].step;
          final at = '$why: ${step.question}';
          expect(t.takeException(), isNull, reason: at);
          expect(_cut(t), isEmpty, reason: at);
          expect(spoiledText(t), isEmpty, reason: at);
          expect(_reachable(t, _skip, size), isTrue, reason: at);
          final page = t.getRect(find.byType(MoreBelow));
          final all = [
            for (var o = 0; o < step.options.length; o++)
              t.getRect(find.byKey(Key('option_$o'))).bottom <= page.bottom + 1
          ];
          if (all.contains(false)) {
            expect(font, 2.0, reason: at);
            expect(more, findsOneWidget, reason: at);
          }
        });
      }
    });
  }
}
