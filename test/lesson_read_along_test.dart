import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// صوت وهمي يعلن موضعه: الاختبار يحرّك الموضع وينهي المقطع بنفسه.
class _ProgressAudio implements LessonAudio, AudioProgress {
  final played = <String>[];
  int stops = 0;
  final _pos = StreamController<Duration>.broadcast(sync: true);
  Completer<void>? _clip;

  @override
  Stream<Duration> get position => _pos.stream;

  void at(int ms) => _pos.add(Duration(milliseconds: ms));
  void finish() => _clip?.complete();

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

const _clip = 'assets/audio/atfal/ra_0.mp3';

/// «بأيّ يد نأكل؟ اليسرى، أو اليمنى، أو بالاثنتين.» بتوقيت كل كلمة.
Map<String, dynamic> _step(
        {Object? marks = const [40, 470, 700, 2320, 3190, 3400, 4260, 4450]}) =>
    {
      'type': 'choose',
      'question': 'بأيّ يد نأكل؟',
      'options': ['اليسرى', 'اليمنى', 'بالاثنتين'],
      'answer': 1,
      'audio': _clip,
      if (marks != null) 'audio_marks': marks,
    };

Lesson _lesson(String band, [Map<String, dynamic>? step]) => Lesson.fromJson({
      'id': 'ra',
      'title': 'آداب الطعام',
      'band': band,
      'source_type': 'educational',
      'audio_license': 'ترخيص',
      'steps': [
        step ?? _step(),
        {'type': 'reward', 'stars': 3},
      ],
    });

Future<void> _open(WidgetTester t, Lesson lesson, LessonAudio audio) async {
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => const LessonScreen(lessonId: 'ra')),
  ]);
  await t.pumpWidget(ProviderScope(
    overrides: [
      lessonProvider('ra').overrideWith((_) async => lesson),
      lessonAudioProvider.overrideWithValue(audio),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await t.pumpAndSettle();
}

/// الكلمة الملوّنة الآن في السؤال (أو في نص [key])، أو null.
String? _lit(WidgetTester t, [String key = 'question_text']) {
  final text = t.widget<Text>(find
      .descendant(of: find.byKey(Key(key)), matching: find.byType(Text))
      .first);
  for (final c in (text.textSpan as TextSpan?)?.children ?? const []) {
    if (c is TextSpan && c.style?.backgroundColor != null) return c.text;
  }
  return null;
}

/// الخيارات المتوهّجة الآن.
List<int> _glowing(WidgetTester t) => [
      for (var i = 0; i < 3; i++)
        if (t.widget<AnimatedScale>(find.byKey(Key('option_glow_$i'))).scale >
            1)
          i,
    ];

Map<String, dynamic> _json(Map<String, dynamic> step) => {
      'id': 'x',
      'title': 't',
      'band': 'atfal',
      'source_type': 'educational',
      'audio_license': 'ترخيص',
      'steps': [step],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('word timings of a question clip', () {
    test('the clip reads the question, then each option after «أو»', () {
      final s = _lesson('atfal').steps.first;
      expect(s.leadWords, 3);
      expect([for (var w = 0; w < 8; w++) s.optionAt(w)],
          [-1, -1, -1, 0, 0, 1, 1, 2]);
    });

    test('a clip that reads the question only lights no option', () {
      final s = _lesson('atfal', _step(marks: [0, 300, 600])).steps.first;
      expect(s.audioMarks, [0, 300, 600]);
      expect(s.optionAt(2), -1);
    });

    test('options of several words count every word', () {
      final s = Lesson.fromJson(_json({
        'type': 'choose',
        'question': 'من أين نأكل في الطبق؟',
        'options': ['من أمام غيري', 'مما يليني'],
        'answer': 1,
        'audio': _clip,
        'audio_marks': [0, 1, 2, 3, 4, 10, 11, 12, 13, 20, 21],
      })).steps.first;
      expect([for (var w = 5; w < 11; w++) s.optionAt(w)], [0, 0, 0, 0, 1, 1]);
    });

    test('a reading passage times its own words', () {
      final s = Lesson.fromJson(_json({
        'type': 'read',
        'prompt': 'ذهب علي إلى المسجد.',
        'audio': _clip,
        'audio_marks': [0, 400, 800, 1200],
      })).steps.first;
      expect(s.leadWords, 4);
    });

    test('timings that do not fit the spoken words are rejected', () {
      for (final bad in [
        _step(marks: [0, 300, 600, 900]), // لا سؤال وحده ولا مع الخيارات
        _step(marks: [0, 300, 200]), // غير مرتّبة
        {..._step(), 'audio': null}, // بلا صوت
      ]) {
        expect(() => Lesson.fromJson(_json(bad)), throwsFormatException,
            reason: '$bad');
      }
    });

    test('every bundled lesson step with a voice has its word timings', () {
      // ما عدا مقاطع دروس الحروف الأولى: نُطقت بأسماء الحروف لا بنص الشاشة.
      var timed = 0;
      for (final f in Directory('assets/content/lessons').listSync()) {
        final j =
            jsonDecode(File(f.path).readAsStringSync()) as Map<String, dynamic>;
        final lesson = Lesson.fromJson(j);
        if (lesson.textFreeForChild) continue;
        for (final s in lesson.steps) {
          if (s.audio == null ||
              (s.type != StepType.choose && s.type != StepType.read)) {
            continue;
          }
          if (s.audioMarks == null) {
            expect(s.audio, contains('/a_arabic_'),
                reason: '${lesson.id}: ${s.audio}');
          } else {
            timed++;
          }
        }
      }
      expect(timed, greaterThan(1800));
    });
  });

  testWidgets(
      'young children hear the question by itself, word by word, '
      'and the option being read glows', (t) async {
    final audio = _ProgressAudio();
    await _open(t, _lesson('atfal'), audio);
    expect(audio.played, [_clip]);
    expect(_lit(t), isNull);

    audio.at(0);
    await t.pump();
    expect(_lit(t), 'بأيّ');
    audio.at(700);
    await t.pump();
    expect(_lit(t), 'نأكل؟');
    expect(_glowing(t), isEmpty);

    // «اليسرى، أو» ثم «اليمنى»: الخيار يتوهّج والسؤال يهدأ.
    audio.at(2400);
    await t.pump();
    expect(_lit(t), isNull);
    expect(_glowing(t), [0]);
    audio.at(3200);
    await t.pump();
    expect(_glowing(t), [0]);
    audio.at(3400);
    await t.pump();
    expect(_glowing(t), [1]);

    // انتهى المقطع: لا تلوين.
    audio.finish();
    await t.pumpAndSettle();
    expect(_glowing(t), isEmpty);
    expect(_lit(t), isNull);

    // سماعة السؤال تعيده من أوله.
    await t.tap(find.byKey(const Key('question_audio')));
    await t.pump();
    expect(audio.played, [_clip, _clip]);
    audio.at(100);
    await t.pump();
    expect(_lit(t), 'بأيّ');
  });

  testWidgets('choosing an answer silences the reading', (t) async {
    final audio = _ProgressAudio();
    await _open(t, _lesson('atfal'), audio);
    audio.at(3400);
    await t.pump();
    expect(_glowing(t), [1]);
    await t.tap(find.byKey(const Key('option_1')));
    await t.pumpAndSettle();
    expect(audio.stops, 1);
    expect(find.byKey(const Key('well_done')), findsOneWidget);
    // موضع متأخر من المقطع المُسكَت لا يعيد التلوين.
    audio.at(4300);
    await t.pump();
    expect(_glowing(t), isEmpty);
  });

  testWidgets('older children read first; the speaker reads along on request',
      (t) async {
    final audio = _ProgressAudio();
    await _open(t, _lesson('nashia'), audio);
    expect(audio.played, isEmpty);
    await t.tap(find.byKey(const Key('question_audio')));
    await t.pump();
    expect(audio.played, [_clip]);
    audio.at(500);
    await t.pump();
    expect(_lit(t), 'يد');
  });

  testWidgets(
      'a reading passage lights its words, and moving on mid-clip '
      'does not count as hearing the next step', (t) async {
    final audio = _ProgressAudio();
    final lesson = Lesson.fromJson({
      'id': 'ra',
      'title': 'قطعة',
      'band': 'nashia',
      'source_type': 'educational',
      'audio_license': 'ترخيص',
      'steps': [
        {
          'type': 'read',
          'prompt': 'ذهب علي إلى المسجد.',
          'audio': _clip,
          'audio_marks': [0, 400, 800, 1200],
        },
        {'type': 'listen', 'prompt': '🕌', 'audio': 'assets/audio/x/ra_1.mp3'},
        {'type': 'reward', 'stars': 3},
      ],
    });
    await _open(t, lesson, audio);
    expect(audio.played, isEmpty);
    await t.tap(find.byKey(const Key('listen_button')));
    await t.pump();
    audio.at(500);
    await t.pump();
    expect(_lit(t, 'read_passage'), 'علي');
    await t.tap(find.byKey(const Key('next_button')));
    await t.pumpAndSettle();
    expect(audio.stops, 1);
    // خطوة الاستماع الجديدة تنتظر أن يسمعها الطفل.
    expect(find.byKey(const Key('listen_button')), findsOneWidget);
    expect(find.byKey(const Key('next_button')), findsNothing);
  });

  testWidgets('a clip without word timings plays without lighting anything',
      (t) async {
    final audio = _ProgressAudio();
    await _open(t, _lesson('atfal', _step(marks: null)), audio);
    expect(audio.played, [_clip]);
    audio.at(3400);
    await t.pump();
    expect(_lit(t), isNull);
    expect(_glowing(t), isEmpty);
  });
}
