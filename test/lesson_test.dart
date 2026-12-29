import 'dart:io';
import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/core/widgets/stars_won.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/data/models/child.dart';

class _FastAudio implements LessonAudio {
  final played = <String>[];
  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  audioTests();
  chooseTests();

  group('Lesson model', () {
    test('parses the bundled toddler Fatiha lesson (audio only, no typed text)',
        () async {
      final raw = await rootBundle
          .loadString('assets/content/lessons/t_listen_fatiha.json');
      final l = Lesson.fromJsonString(raw);
      expect(l.id, 't_listen_fatiha');
      expect(l.band, AgeBand.buraem);
      expect(l.sourceType, 'quran');
      expect(l.textFreeForChild, isTrue);
      expect(l.rewardStars, 3);
      expect(l.steps.first.type, StepType.surah);
      expect(l.steps.first.surah, 1);
      expect(raw.contains('بِسْمِ'), isFalse);
    });

    test('rejects missing source_type', () {
      expect(
        () => Lesson.fromJson({
          'id': 'x',
          'title': 'x',
          'band': 'buraem',
          'steps': [
            {'type': 'listen'}
          ],
        }),
        throwsFormatException,
      );
    });

    test('audio requires a license', () {
      Map<String, dynamic> base() => {
            'id': 'x',
            'title': 'x',
            'band': 'buraem',
            'source_type': 'quran',
            'steps': [
              {'type': 'listen'}
            ],
          };
      expect(() => Lesson.fromJson({...base(), 'audio': 'assets/audio/x.mp3'}),
          throwsFormatException);
      expect(
          () => Lesson.fromJson({
                ...base(),
                'audio': 'assets/audio/x.mp3',
                'audio_license': '  ',
              }),
          throwsFormatException);
      final ok = Lesson.fromJson({
        ...base(),
        'audio': 'assets/audio/x.mp3',
        'audio_license': 'ترخيص تجريبي',
      });
      expect(ok.hasAudio, isTrue);
      expect(Lesson.fromJson(base()).hasAudio, isFalse);
    });

    test('rejects empty steps and unknown band', () {
      expect(
        () => Lesson.fromJson({
          'id': 'x',
          'title': 'x',
          'band': 'buraem',
          'source_type': 'quran',
          'steps': [],
        }),
        throwsFormatException,
      );
      expect(
        () => Lesson.fromJson({
          'id': 'x',
          'title': 'x',
          'band': 'zzz',
          'source_type': 'quran',
          'steps': [
            {'type': 'listen'}
          ],
        }),
        throwsFormatException,
      );
    });
  });

  group('Progress', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      await databaseFactory.setDatabasesPath(
          Directory.systemTemp.createTempSync('buraq_test').path);
      await AppDatabase.instance.close();
    });

    test('stars awarded once only', () async {
      final id = await ChildRepository().add(const ChildDraft(
        nickname: 'نجم',
        avatar: 'star',
        birthYear: 2022,
        birthMonth: 1,
      ));
      final repo = ProgressRepository();
      expect(await repo.complete(childId: id, lessonId: 'a', stars: 3), 3);
      expect(await repo.complete(childId: id, lessonId: 'a', stars: 3), 0);
      expect(await repo.isDone(id, 'a'), isTrue);
      final child = await ChildRepository().byId(id);
      expect(child!.stars, 3);
    });
  });

  testWidgets('lesson flow: listen, repeat x3, reward', (tester) async {
    final lesson = Lesson.fromJson({
      'id': 't',
      'title': 'درس',
      'band': 'buraem',
      'source_type': 'educational',
      'steps': [
        {'type': 'listen'},
        {'type': 'repeat', 'times': 3},
        {'type': 'reward', 'stars': 3},
      ],
    });
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const LessonScreen(lessonId: 't')),
      GoRoute(path: '/home', builder: (_, __) => const Text('home')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        lessonProvider('t').overrideWith((_) async => lesson),
        lessonAudioProvider.overrideWithValue(_FastAudio()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (c, w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.pumpAndSettle();

    // البراعم: لا عنوان مكتوب للطفل
    expect(find.text('درس'), findsNothing);
    expect(find.byKey(const Key('next_button')), findsNothing);
    await tester.tap(find.byKey(const Key('listen_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next_button')));
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      expect(find.byKey(const Key('next_button')), findsNothing);
      await tester.tap(find.byKey(const Key('repeat_button')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('next_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('finish_button')), findsOneWidget);
    expect(tester.widgetList<StarMark>(find.byType(StarMark)).map((s) => s.won),
        [true, true, true]);
    // البراعم: فكرة لعب للوالدين في النهاية.
    expect(find.byKey(const Key('co_play_card')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('finish_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finish_button')));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}

void audioTests() {
  test('lesson without audio completes via fallback and never builds a player',
      () async {
    final audio = AssetLessonAudio(fallbackDuration: Duration.zero);
    final lesson = Lesson.fromJson({
      'id': 'x',
      'title': 'x',
      'band': 'buraem',
      'source_type': 'educational',
      'steps': [
        {'type': 'listen'}
      ],
    });
    await audio.play(lesson);
    await audio.stop();
  });
}

void chooseTests() {
  test('question audio needs the lesson audio_license', () {
    final step = {
      'type': 'choose',
      'question': 'س؟',
      'options': ['أ', 'ب'],
      'answer': 0,
      'audio': 'assets/audio/atfal/x_0.mp3',
    };
    expect(
        () => Lesson.fromJson({
              'id': 'x',
              'title': 't',
              'band': 'atfal',
              'source_type': 'educational',
              'steps': [step],
            }),
        throwsFormatException);
    final ok = Lesson.fromJson({
      'id': 'x',
      'title': 't',
      'band': 'atfal',
      'source_type': 'educational',
      'audio_license': 'ترخيص',
      'steps': [step],
    });
    expect(ok.steps.first.audio, 'assets/audio/atfal/x_0.mp3');
  });

  testWidgets('choose step with audio shows a speaker that plays the question',
      (tester) async {
    final lesson = Lesson.fromJson({
      'id': 'qa',
      'title': 'حروفي',
      'band': 'atfal',
      'source_type': 'educational',
      'audio_license': 'ترخيص',
      'steps': [
        {
          'type': 'choose',
          'question': 'أيّ صورة تبدأ بحرف الباء؟',
          'options': ['🍎', '🦆'],
          'answer': 1,
          'audio': 'assets/audio/atfal/qa_0.mp3',
        },
        {'type': 'reward', 'stars': 3},
      ],
    });
    final audio = _FastAudio();
    final router = GoRouter(routes: [
      GoRoute(
          path: '/', builder: (_, __) => const LessonScreen(lessonId: 'qa')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        lessonProvider('qa').overrideWith((_) async => lesson),
        lessonAudioProvider.overrideWithValue(audio),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    // الأطفال (5–7): السؤال يُقرأ وحده أول ما يظهر، والسماعة تعيده.
    expect(audio.played, ['assets/audio/atfal/qa_0.mp3']);
    await tester.tap(find.byKey(const Key('question_audio')));
    await tester.pump();
    expect(audio.played,
        ['assets/audio/atfal/qa_0.mp3', 'assets/audio/atfal/qa_0.mp3']);
  });

  testWidgets(
      'toddler game: no text, question plays by itself, step audio for listen',
      (tester) async {
    final lesson = Lesson.fromJson({
      'id': 'tg',
      'title': 'لعبة',
      'band': 'buraem',
      'source_type': 'educational',
      'audio_license': 'ترخيص',
      'steps': [
        {'type': 'listen', 'prompt': '🦆', 'audio': 'assets/audio/b/tg_1.mp3'},
        {
          'type': 'choose',
          'question': 'أيّ صورة تبدأ بحرف الباء؟',
          'options': ['🍎', '🦆'],
          'option_labels': ['تفاحة', 'بطة'],
          'answer': 1,
          'audio': 'assets/audio/b/tg_2.mp3',
        },
        {'type': 'reward', 'stars': 2},
      ],
    });
    final audio = _FastAudio();
    final router = GoRouter(routes: [
      GoRoute(
          path: '/', builder: (_, __) => const LessonScreen(lessonId: 'tg')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        lessonProvider('tg').overrideWith((_) async => lesson),
        lessonAudioProvider.overrideWithValue(audio),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is EmojiOrText && w.text == '🦆'),
        findsOneWidget);
    await tester.tap(find.byKey(const Key('listen_button')));
    await tester.pumpAndSettle();
    expect(audio.played, ['assets/audio/b/tg_1.mp3']);
    await tester.tap(find.byKey(const Key('next_button')));
    await tester.pumpAndSettle();
    expect(audio.played.last, 'assets/audio/b/tg_2.mp3');
    expect(find.text('أيّ صورة تبدأ بحرف الباء؟'), findsNothing);
    expect(find.byKey(const Key('parent_reads_question')), findsNothing);
    expect(find.text('بطة'), findsNothing);
    expect(find.byKey(const Key('question_audio')), findsOneWidget);
  });

  testWidgets(
      'toddler game without audio yet: the parent sees the question small',
      (tester) async {
    final lesson = Lesson.fromJson({
      'id': 'tn',
      'title': 'لعبة',
      'band': 'buraem',
      'source_type': 'educational',
      'steps': [
        {
          'type': 'choose',
          'question': 'نأكل باليد اليمنى؟',
          'options': ['👍', '👎'],
          'answer': 0,
        },
        {'type': 'reward', 'stars': 2},
      ],
    });
    final router = GoRouter(routes: [
      GoRoute(
          path: '/', builder: (_, __) => const LessonScreen(lessonId: 'tn')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        lessonProvider('tn').overrideWith((_) async => lesson),
        lessonAudioProvider.overrideWithValue(_FastAudio()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('parent_reads_question')), findsOneWidget);
    expect(find.byKey(const Key('question_audio')), findsNothing);
  });

  testWidgets(
      'choose step: wrong answer allows retry, right answer unlocks next',
      (tester) async {
    final lesson = Lesson.fromJson({
      'id': 'c',
      'title': 'حروفي',
      'band': 'atfal',
      'source_type': 'educational',
      'steps': [
        {
          'type': 'choose',
          'prompt': 'ب',
          'question': 'أيّ صورة تبدأ بهذا الحرف؟',
          'options': ['🍎', '🦆'],
          'option_labels': ['تفاحة', 'بطة'],
          'answer': 1,
        },
        {'type': 'reward', 'stars': 3},
      ],
    });
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const LessonScreen(lessonId: 'c')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [lessonProvider('c').overrideWith((_) async => lesson)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    // الفئات الأكبر ترى العنوان
    expect(find.text('حروفي'), findsOneWidget);
    expect(find.text('ب'), findsOneWidget);
    expect(find.byKey(const Key('question_audio')), findsNothing);

    await tester.tap(find.byKey(const Key('option_0')));
    await tester.pump();
    expect(find.text('حاول مرة أخرى'), findsOneWidget);
    expect(find.byKey(const Key('mascot')), findsOneWidget); // الفانوس يفكّر
    expect(find.byKey(const Key('next_button')), findsNothing);

    await tester.tap(find.byKey(const Key('option_1')));
    await tester.pump();
    expect(find.text('حاول مرة أخرى'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('next_button')));
    await tester.tap(find.byKey(const Key('next_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('finish_button')), findsOneWidget);
  });

  testWidgets('the rule line shows under «أحسنت!» only after the right answer',
      (tester) async {
    const tip = '«أمسِ» يدلّ على الماضي، فننفي بـ«لم» ونجزم الفعل: لم أذهبْ.';
    final lesson = Lesson.fromJson({
      'id': 'tp',
      'title': 'أدوات النفي',
      'band': 'nashia',
      'source_type': 'educational',
      'steps': [
        {
          'type': 'choose',
          'question': '___ أذهبْ إلى السوق أمسِ.',
          'options': ['لن', 'لم', 'لا'],
          'answer': 1,
          'tip': tip,
        },
        {'type': 'reward', 'stars': 3},
      ],
    });
    final router = GoRouter(routes: [
      GoRoute(
          path: '/', builder: (_, __) => const LessonScreen(lessonId: 'tp')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [lessonProvider('tp').overrideWith((_) async => lesson)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('choose_tip')), findsNothing);

    // الخطأ لا يكشف القاعدة (فيها الإجابة).
    await tester.tap(find.byKey(const Key('option_0')));
    await tester.pump();
    expect(find.text('حاول مرة أخرى'), findsOneWidget);
    expect(find.byKey(const Key('choose_tip')), findsNothing);

    await tester.tap(find.byKey(const Key('option_1')));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byKey(const Key('well_done')),
            matching: find.byKey(const Key('choose_tip'))),
        findsOneWidget);
    expect(find.text(tip), findsOneWidget);
    // اللوحة ما زالت فيها «التالي»، ولا تخرج عن الشاشة.
    expect(find.byKey(const Key('next_button')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // السؤال التالي (المكافأة) بلا قاعدة.
    await tester.tap(find.byKey(const Key('next_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('choose_tip')), findsNothing);
  });

  test('a rule line belongs to a choose step and has text', () {
    Map<String, dynamic> lesson(Map<String, dynamic> s) => {
          'id': 'x',
          'title': 'x',
          'band': 'nashia',
          'source_type': 'educational',
          'steps': [s],
        };
    final ok = Lesson.fromJson(lesson({
      'type': 'choose',
      'question': 'q',
      'options': ['a', 'b'],
      'answer': 0,
      'tip': 'لأن…',
    }));
    expect(ok.steps.single.tip, 'لأن…');
    expect(
        () => Lesson.fromJson(lesson({
              'type': 'choose',
              'question': 'q',
              'options': ['a', 'b'],
              'answer': 0,
              'tip': '  ',
            })),
        throwsFormatException);
    expect(
        () => Lesson.fromJson(
            lesson({'type': 'reward', 'stars': 3, 'tip': 'لأن…'})),
        throwsFormatException);
  });

  test('choose step validation', () {
    Map<String, dynamic> step(Map<String, dynamic> extra) => {
          'id': 'x',
          'title': 'x',
          'band': 'atfal',
          'source_type': 'educational',
          'steps': [
            {'type': 'choose', 'question': 'q', ...extra}
          ],
        };
    expect(
        () => Lesson.fromJson(step({
              'options': ['a']
            })),
        throwsFormatException);
    expect(
        () => Lesson.fromJson(step({
              'options': ['a', 'b'],
              'answer': 2
            })),
        throwsFormatException);
    expect(
        () => Lesson.fromJson(step({
              'options': ['a', 'b'],
              'option_labels': ['x'],
            })),
        throwsFormatException);
  });
}
