import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/letter_sounds.dart';
import 'package:buraq/domain/letter_trace.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:buraq/features/trace/trace_screens.dart';

import 'helpers/narrow_phone.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// يسجّل ما شُغّل من أصوات بدل تشغيلها.
class _Audio implements LessonAudio {
  final played = <String>[];
  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}

Child _kid({int birthYear = 2020}) => Child(
    id: 6,
    nickname: 'يوسف',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1);

const _n = 72;

/// حرف تجريبي: عمود في الوسط ونقطة تحته (مثل حرف بنقطة).
TraceGrid _barAndDot() {
  final m = List<bool>.filled(_n * _n, false);
  void fill(double x0, double y0, double x1, double y1) {
    for (var j = 0; j < _n; j++) {
      for (var i = 0; i < _n; i++) {
        final x = (i + 0.5) / _n, y = (j + 0.5) / _n;
        if (x >= x0 && x <= x1 && y >= y0 && y <= y1) m[j * _n + i] = true;
      }
    }
  }

  fill(0.45, 0.15, 0.55, 0.75);
  fill(0.46, 0.82, 0.54, 0.9);
  return TraceGrid(_n, m);
}

/// يمشي على العمود من أعلاه لأسفله.
void _traceBar(TraceAttempt a, {double x = 0.5}) {
  for (var y = 0.15; y <= 0.75; y += 0.01) {
    a.add(x, y);
  }
}

void main() {
  group('tracing', () {
    test('the letter splits into its body and its dot', () {
      expect(_barAndDot().parts.length, 2);
    });

    test('the body alone is not enough: the dot must be placed too', () {
      final a = TraceAttempt(_barAndDot());
      _traceBar(a);
      expect(a.allParts, isFalse);
      expect(a.passed, isFalse);
      expect(a.stars, 0);
      a.add(0.5, 0.86);
      expect(a.allParts, isTrue);
      expect(a.passed, isTrue);
      expect(a.stars, 3);
    });

    test('scribbling away from the letter does not pass', () {
      final a = TraceAttempt(_barAndDot());
      _traceBar(a);
      a.add(0.5, 0.86);
      for (var k = 0; k < 120; k++) {
        a.add(0.1 + (k % 10) * 0.01, 0.1 + (k ~/ 10) * 0.05);
      }
      expect(a.outside, greaterThan(TraceAttempt.maxOutside));
      expect(a.passed, isFalse);
    });

    test('a wobbly trace still passes, with fewer stars', () {
      final a = TraceAttempt(_barAndDot());
      _traceBar(a, x: 0.48);
      a.add(0.5, 0.86);
      for (var k = 0; k < 14; k++) {
        a.add(0.3, 0.2 + k * 0.04);
      }
      expect(a.passed, isTrue);
      expect(a.stars, inInclusiveRange(1, 2));
    });

    test('the book keeps the best stars of each letter', () {
      var b = const TraceBook();
      b = b.record('ب', 2);
      b = b.record('ب', 1);
      expect(b.starsOf('ب'), 2);
      b = b.record('ب', 3).record('x', 3).record('ت', 0);
      expect(b.starsOf('ب'), 3);
      expect(b.done, 1);
      final back = TraceBook.decode(b.encode());
      expect(back.best, {'ب': 3});
    });

    test('broken saved data is ignored', () {
      expect(TraceBook.decode('{').best, isEmpty);
      expect(
          TraceBook.decode('{"s":{"ب":2,"q":3,"ت":9,"ث":"3"}}').best, {'ب': 2});
    });

    test('every letter has its name', () {
      expect(arabicLetterNames.length, arabicLetters.length);
    });
  });

  group('trace screens', () {
    late _Audio audio;

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<_MemSettings> open(WidgetTester t, Widget screen,
        {Child? kid, TraceBook? saved}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = kid ?? _kid();
      final s = _MemSettings();
      if (saved != null) s.data[TraceBook.key(k.id)] = saved.encode();
      audio = _Audio();
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => screen),
        GoRoute(
            path: '/trace/:letter',
            builder: (_, at) => TraceLetterScreen(
                index: int.parse(at.pathParameters['letter']!))),
      ]);
      addTearDown(router.dispose);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
          lessonAudioProvider.overrideWithValue(audio),
          glyphShapeProvider.overrideWith(
              (ref, letter) async => GlyphShape.withGrid(letter, _barAndDot())),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, page) =>
              Directionality(textDirection: TextDirection.rtl, child: page!),
        ),
      ));
      await settle(t);
      return s;
    }

    /// يكتب الحرف كله على الشاشة: العمود ثم النقطة.
    Future<void> write(WidgetTester t) async {
      final canvas = find.byKey(const Key('trace_canvas'));
      final origin = t.getTopLeft(canvas);
      final side = t.getSize(canvas).width;
      final g = await t.startGesture(origin + const Offset(0.5, 0.15) * side);
      for (var y = 0.17; y <= 0.75; y += 0.02) {
        await g.moveTo(origin + Offset(0.5, y) * side);
      }
      await g.up();
      await t.tapAt(origin + const Offset(0.5, 0.86) * side);
      await settle(t);
    }

    testWidgets('the letters show the stars just earned', (t) async {
      await open(t, const TraceLettersScreen(),
          saved: const TraceBook({'ت': 1}));
      expect(find.text('1/28'), findsOneWidget);
      await t.tap(find.byKey(const Key('trace_letter_1')));
      await settle(t);
      await write(t);
      expect(find.byKey(const Key('trace_done')), findsOneWidget);
      await t.pageBack();
      await settle(t);
      expect(find.text('2/28'), findsOneWidget);
    });

    testWidgets('all 28 letters with the stars already earned', (t) async {
      await open(t, const TraceLettersScreen(),
          saved: const TraceBook({'ب': 3, 'ت': 1}));
      expect(find.text('اكتب الحروف'), findsOneWidget);
      expect(find.text('2/28'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        expect(find.byKey(Key('trace_letter_$i')), findsOneWidget);
      }
      expect(find.bySemanticsLabel('حرف الباء'), findsOneWidget);
    });

    testWidgets('tracing the body and the dot earns stars and saves them',
        (t) async {
      final s = await open(t, const TraceLetterScreen(index: 1),
          saved: const TraceBook({'ت': 2}));
      expect(find.text('اكتب حرف الباء'), findsOneWidget);
      // صوت الحرف يُسمع حين يظهر.
      expect(audio.played, [letterSoundClip('ب')]);
      final canvas = find.byKey(const Key('trace_canvas'));
      final origin = t.getTopLeft(canvas);
      final side = t.getSize(canvas).width;
      Offset at(double x, double y) => origin + Offset(x * side, y * side);

      final g = await t.startGesture(at(0.5, 0.15));
      for (var y = 0.17; y <= 0.75; y += 0.02) {
        await g.moveTo(at(0.5, y));
      }
      await g.up();
      await t.pump();
      // بلا النقطة لا ينجح.
      expect(find.byKey(const Key('trace_done')), findsNothing);

      await t.tapAt(at(0.5, 0.86));
      await settle(t);
      expect(find.byKey(const Key('trace_done')), findsOneWidget);
      expect(find.text('أحسنت!'), findsOneWidget);
      // ونجوم بقية الحروف كما هي.
      expect(TraceBook.decode(s.data[TraceBook.key(6)]).best, {'ت': 2, 'ب': 3});

      await t.tap(find.byKey(const Key('trace_next_done')));
      await settle(t);
      expect(find.text('اكتب حرف التاء'), findsOneWidget);
      expect(find.byKey(const Key('trace_done')), findsNothing);
      expect(audio.played, [letterSoundClip('ب'), letterSoundClip('ت')]);
    });

    testWidgets('fewer stars: the letter can be written again', (t) async {
      final s = await open(t, const TraceLetterScreen(index: 1));
      final canvas = find.byKey(const Key('trace_canvas'));
      final origin = t.getTopLeft(canvas);
      final side = t.getSize(canvas).width;
      Offset at(double x, double y) => origin + Offset(x * side, y * side);

      final g = await t.startGesture(at(0.5, 0.15));
      for (var y = 0.17; y <= 0.75; y += 0.02) {
        await g.moveTo(at(0.5, y));
      }
      await g.up();
      // وخط صغير بعيد عن الحرف.
      final away = await t.startGesture(at(0.1, 0.3));
      await away.moveTo(at(0.1, 0.4));
      await away.up();
      await t.tapAt(at(0.5, 0.86));
      await settle(t);
      expect(TraceBook.decode(s.data[TraceBook.key(6)]).starsOf('ب'), 2);
      await fitsNarrowPhone(t, 'trace_done');

      await t.tap(find.byKey(const Key('trace_again')));
      await settle(t);
      expect(find.text('اكتب حرف الباء'), findsOneWidget);
      expect(find.byKey(const Key('trace_done')), findsNothing);
    });

    testWidgets('little ones trace without words', (t) async {
      await open(t, const TraceLetterScreen(index: 0),
          kid: _kid(birthYear: 2023));
      expect(find.text('اكتب حرف الألف'), findsNothing);
      expect(find.byKey(const Key('trace_canvas')), findsOneWidget);
      // ومن لا يقرأ يعيد سماع الحرف بزر السماعة.
      await t.tap(find.byKey(const Key('trace_speak')));
      await settle(t);
      expect(audio.played, [letterSoundClip('ا'), letterSoundClip('ا')]);
    });
  });
}
