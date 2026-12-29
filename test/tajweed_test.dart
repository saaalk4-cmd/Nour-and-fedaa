import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/ayah_words.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/home/sections.dart';
import 'package:buraq/features/lesson/ayah_steps.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// دروس «أحكام التجويد»: خطوة الآية بالمرجع وكلماتها الملوّنة، والسؤال على آية،
/// ودروسها العشرة التي اعتمدها المراجع الشرعي (ورقة المراجعة 12).
List<Map<String, dynamic>> _fixture(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>();

/// الإخلاص والفاتحة من ملفات المصدر المحفوظة للاختبار (لا نص يُكتب يدويًا).
Surah _ikhlas() => parseSurah(112, _fixture(112), fatiha: _fixture(1));

class _FakeSource implements QuranSource {
  _FakeSource({this.fail = false, this.arrives});
  bool fail;

  /// إنترنت بطيء: لا تصل السورة إلا معه.
  final Future<void>? arrives;

  @override
  Future<Surah> surah(int n) async {
    await arrives;
    if (fail) throw const QuranDataException('offline');
    return parseSurah(n, _fixture(n), fatiha: n == 1 ? null : _fixture(1));
  }
}

class _FakePlayer implements QuranPlayer {
  final played = <String>[];
  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    for (var r = 0; r < repeatEach; r++) {
      played.addAll(urls);
    }
  }

  @override
  Future<void> stop() async {}
}

Map<String, dynamic> _lessonJson(List<Map<String, dynamic>> steps) => {
      'id': 'tj',
      'title': 'الإدغام',
      'band': 'nashia',
      'section': 'tajweed',
      'source_type': 'scholars',
      'steps': [
        ...steps,
        {'type': 'reward', 'stars': 3},
      ],
    };

void main() {
  group('ayah words', () {
    test('words are split on spaces; pause marks are not words', () {
      final a = _ikhlas().ayahs[3].text;
      final n = ayahWordCount(a);
      expect(n, a.split(' ').length);
      // علامة وقف بين آيتين من المصدر: لا تُعدّ كلمة ولا تغيّر الأرقام بعدها.
      final joined = '$a ۚ ${_ikhlas().ayahs[0].text}';
      final tokens = ayahTokens(joined);
      expect(tokens[n].word, isNull);
      expect(tokens[n + 1].word, n);
      expect(ayahWordCount(joined), n + ayahWordCount(_ikhlas().ayahs[0].text));
      expect(isAyahWord('ۖ'), isFalse);
      expect(isAyahWord('۞'), isFalse);
    });

    test('the basmala is not counted in the first ayah', () {
      final s = _ikhlas();
      final first = ayahTokens(s.ayahs.first.text);
      expect(first.first.text, isNot(ayahTokens(s.basmala!.text).first.text));
    });

    test('marked words are the numbered words, in order', () {
      final a = _ikhlas().ayahs[3].text;
      final words = a.split(' ');
      expect(markedWords(a, [1, 2]), [words[1], words[2]]);
      expect(markedWords(a, [99]), isEmpty);
    });
  });

  group('ayah step format', () {
    LessonStep parse(Map<String, dynamic> j) => LessonStep.fromJson(j);
    final ok = {
      'type': 'ayah',
      'surah': 112,
      'ayah': 4,
      'words': [1, 2],
      'prompt': 'نون ساكنة بعدها لام: إدغام بلا غنّة.',
    };

    test('an ayah step keeps its reference, words and explanation', () {
      final s = parse(ok);
      expect(s.type, StepType.ayah);
      expect((s.surah, s.ayah), (112, 4));
      expect(s.words, [1, 2]);
      expect(s.prompt, ok['prompt']);
    });

    test('bad references are rejected', () {
      for (final bad in [
        {...ok, 'surah': 0},
        {...ok, 'surah': 115},
        {...ok, 'ayah': 0},
        {...ok, 'words': <int>[]},
        {
          ...ok,
          'words': [2, 1]
        },
        {
          ...ok,
          'words': [1, 1]
        },
        {...ok, 'prompt': ' '},
        {
          'type': 'ayah',
          'surah': 112,
          'ayah': 4,
          'words': [1]
        },
        // مرجع آية على خطوة غير الآية والاختيار.
        {
          'type': 'listen',
          'surah': 112,
          'ayah': 4,
          'words': [1]
        },
      ]) {
        expect(() => parse(bad), throwsFormatException, reason: '$bad');
      }
    });

    test('a question can sit on an ayah', () {
      final s = parse({
        'type': 'choose',
        'question': 'ما حكم النون الساكنة في الكلمتين الملوّنتين؟',
        'options': ['إدغام بلا غنة', 'إظهار'],
        'answer': 0,
        'surah': 112,
        'ayah': 4,
        'words': [1, 2],
      });
      expect((s.surah, s.ayah), (112, 4));
      expect(s.words, [1, 2]);
      expect(
          parse({
            'type': 'choose',
            'question': 'س',
            'options': ['أ', 'ب']
          }).ayah,
          0);
    });
  });

  group('tajweed lessons', () {
    final files = Directory('assets/content/lessons')
        .listSync()
        .whereType<File>()
        .where((f) =>
            f.uri.pathSegments.last.startsWith('tj_') &&
            f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    Map<String, dynamic> read(File f) =>
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;

    test('ten approved lessons per band, each a valid lesson', () {
      expect(files, hasLength(20));
      final bands = <String, int>{};
      for (final f in files) {
        final j = read(f);
        final l = Lesson.fromJsonString(f.readAsStringSync());
        // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 12، 18 ديسمبر 2026).
        expect(j['content_verified'], isTrue, reason: f.path);
        expect(l.section, 'tajweed');
        expect(l.sourceType, 'scholars');
        expect(l.sourceNote, contains('ورقة المراجعة 12'));
        expect(l.sourceNote, isNot(contains('مسودة')));
        expect(l.steps.last.type, StepType.reward);
        bands[l.band.name] = (bands[l.band.name] ?? 0) + 1;
        for (final s in (j['steps'] as List).cast<Map<String, dynamic>>()) {
          if (s.containsKey('ayah')) {
            expect(s['rule'], isA<String>(), reason: '${l.id} $s');
          }
        }
      }
      expect(bands, {'nashia': 10, 'murahiqun': 10});
    });

    test('the same lesson for 8-11 and 12-14', () {
      for (final f in files.where((f) => f.path.contains('tj_n_'))) {
        final n = read(f);
        final m = read(File(f.path.replaceFirst('tj_n_', 'tj_m_')));
        expect(m['band'], 'murahiqun');
        for (final k in n.keys.where((k) => k != 'id' && k != 'band')) {
          expect(jsonEncode(m[k]), jsonEncode(n[k]), reason: '${n['id']} $k');
        }
      }
    });

    test('no Quran text is typed: examples are references only', () {
      for (final f in files) {
        final l = Lesson.fromJsonString(f.readAsStringSync());
        final ayahSteps = l.steps.where((s) => s.ayah > 0).toList();
        expect(ayahSteps, isNotEmpty, reason: l.id);
        for (final s in l.steps) {
          // الشرح والأسئلة بلا تشكيل المصحف (بلا علامات الضبط الخاصة به).
          for (final text in [s.prompt, s.question, ...s.options, s.tip]) {
            if (text == null) continue;
            expect(RegExp('[ٱۖ-ۭ]').hasMatch(text), isFalse,
                reason: '${l.id}: $text');
          }
        }
      }
    });
  });

  group('ayah step on screen', () {
    Future<_FakePlayer> show(WidgetTester t, Lesson lesson,
        {_FakeSource? source, Duration? after}) async {
      final player = _FakePlayer();
      final router = GoRouter(routes: [
        GoRoute(
            path: '/', builder: (_, __) => const LessonScreen(lessonId: 'tj')),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [
          lessonProvider('tj').overrideWith((_) async => lesson),
          quranSourceProvider.overrideWithValue(source ?? _FakeSource()),
          quranPlayerProvider.overrideWithValue(player),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      // دائرة الانتظار تدور ولا تهدأ.
      after == null ? await t.pumpAndSettle() : await t.pump();
      if (after != null) await t.pump(after);
      return player;
    }

    const explained = {
      'type': 'ayah',
      'surah': 112,
      'ayah': 4,
      'words': [1, 2],
      'rule': 'idgham_no_ghunnah',
      'prompt': 'نون ساكنة بعدها لام: إدغام بلا غنّة.',
    };
    const asked = {
      'type': 'choose',
      'question': 'ما نوع القلقلة في الكلمة الملوّنة؟',
      'options': ['قلقلة كبرى', 'قلقلة صغرى'],
      'answer': 0,
      'surah': 112,
      'ayah': 1,
      'words': [3],
      'rule': 'qalqalah_kubra',
    };
    final lesson = Lesson.fromJson(_lessonJson([explained, asked]));

    List<TextSpan> spans(WidgetTester t) {
      final rich = t.widget<Text>(find.byKey(const Key('ayah_text'))).textSpan!
          as TextSpan;
      return rich.children!.cast<TextSpan>();
    }

    testWidgets('the ayah comes from the source with its words coloured',
        (t) async {
      final player = await show(t, lesson);
      final a = _ikhlas().ayahs[3];
      expect(find.byKey(const Key('ayah_card')), findsOneWidget);
      expect(find.textContaining('الآية 4'), findsOneWidget);
      expect(find.byKey(const Key('ayah_explain')), findsOneWidget);
      final marked = [
        for (final s in spans(t))
          if (s.style?.backgroundColor == kAyahMarkBackground) s.text
      ];
      final words = a.text.split(' ');
      // الكلمتان والمسافة بينهما قطعة واحدة ملوّنة.
      expect(marked, [words[1], ' ', words[2]]);
      expect(spans(t).map((s) => s.text).join(), startsWith(a.text));
      // «التالي» ظاهر من غير سماع، والتلاوة تشتغل من الزر.
      expect(find.byKey(const Key('next_button')), findsOneWidget);
      await t.tap(find.byKey(const Key('ayah_play')));
      await t.pumpAndSettle();
      expect(player.played, [a.audioUrl]);
    });

    testWidgets('a question shows its ayah above, then answers as usual',
        (t) async {
      await show(t, lesson);
      await t.tap(find.byKey(const Key('next_button')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ayah_card')), findsOneWidget);
      expect(find.textContaining('الآية 1'), findsOneWidget);
      final last = _ikhlas().ayahs[0].text.split(' ')[3];
      expect(
          spans(t)
              .where((s) => s.style?.backgroundColor == kAyahMarkBackground)
              .map((s) => s.text),
          [last]);
      await t.tap(find.byKey(const Key('option_0')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('well_done')), findsOneWidget);
    });

    // ما تحت الآية لا يظهر قبلها، فلا تدفعه حين تصل والطفل يهمّ بلمسه.
    for (final (what, step) in [
      ('ayah_explain', explained),
      ('option_0', asked),
    ]) {
      final alone = Lesson.fromJson(_lessonJson([step]));
      final under = find.byKey(Key(what));
      final ayah = find.byKey(const Key('ayah_text'));

      testWidgets('$what comes with its ayah', (t) async {
        final arrives = Completer<void>();
        await show(t, alone,
            source: _FakeSource(arrives: arrives.future),
            after: const Duration(seconds: 1));
        expect(under, findsNothing);
        arrives.complete();
        await t.pumpAndSettle();
        expect(ayah, findsOneWidget);
        expect(under, findsOneWidget);
      });

      // إنترنت بطيء: لا معنى له بلا آيته، فينتظرها حتى تصل أو يتعذّر تحميلها.
      testWidgets('$what waits for its ayah as long as it may come', (t) async {
        final arrives = Completer<void>();
        await show(t, alone,
            source: _FakeSource(arrives: arrives.future),
            after: const Duration(seconds: 15));
        expect(under, findsNothing);
        arrives.completeError(const QuranDataException('offline'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('ayah_error')), findsOneWidget);
        expect(under, findsOneWidget);
      });
    }

    testWidgets('offline: a clear message and a retry button', (t) async {
      final source = _FakeSource(fail: true);
      await show(t, lesson, source: source);
      expect(find.byKey(const Key('ayah_error')), findsOneWidget);
      expect(find.byKey(const Key('next_button')), findsOneWidget);
      source.fail = false;
      await t.tap(find.byKey(const Key('surah_retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ayah_error')), findsNothing);
      expect(find.byKey(const Key('ayah_text')), findsOneWidget);
    });
  });

  group('tajweed entry in the quran section', () {
    Lesson lessonFor(String section, AgeBand band, String id) =>
        Lesson.fromJson({
          'id': id,
          'title': 'درس $id',
          'icon': '📖',
          'section': section,
          'band': band.name,
          'source_type': 'educational',
          'steps': [
            {'type': 'listen'}
          ],
        });
    Child kid(int age) => Child(
        id: 3,
        nickname: 'نور',
        avatar: 'star',
        birthYear: DateTime.now().year - age,
        birthMonth: 1);

    Future<void> showQuran(WidgetTester t, int age,
        {required int tajweed}) async {
      final band = bandForAge(age);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) =>
                const SectionScreen(sectionId: SectionIds.quran)),
        GoRoute(
            path: '/section/:id',
            builder: (_, s) =>
                Scaffold(body: Text('section ${s.pathParameters['id']}'))),
      ]);
      await t.pumpWidget(ProviderScope(
        key: ValueKey('$age-$tajweed'),
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(age)),
          sectionLessonsProvider((section: SectionIds.quran, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.quran, band, 'q_$age')]),
          sectionLessonsProvider((section: SectionIds.tajweed, band: band))
              .overrideWith((_) async => [
                    for (var i = 1; i <= tajweed; i++)
                      lessonFor(SectionIds.tajweed, band, 'tj_$i'),
                  ]),
          // «وقفات تدبّر» مدخل آخر في «قرآني»، يُختبر في tadabbur_test.
          sectionLessonsProvider((section: SectionIds.tadabbur, band: band))
              .overrideWith((_) async => const <Lesson>[]),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    test('a sub-section: found by its id, never a tile on the homes', () {
      expect(findSection(SectionIds.tajweed)?.title, 'أحكام التجويد');
      expect(appSections.map((s) => s.id), isNot(contains(SectionIds.tajweed)));
      expect(SectionIds.all, isNot(contains(SectionIds.tajweed)));
    });

    testWidgets('ages 8 to 14 see it once its lessons are in the app',
        (t) async {
      for (final age in [7, 10, 13]) {
        await showQuran(t, age, tajweed: 10);
        final tile = find.byKey(const Key('open_tajweed'));
        if (bandForAge(age) == AgeBand.atfal) {
          expect(tile, findsNothing, reason: 'age $age');
          continue;
        }
        expect(tile, findsOneWidget, reason: 'age $age');
        expect(find.text('10 دروس'), findsOneWidget);
        expect(find.text('درس q_$age'), findsOneWidget);
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(find.text('section tajweed'), findsOneWidget);
      }
    });

    testWidgets('no approved lessons yet, no tile', (t) async {
      await showQuran(t, 10, tajweed: 0);
      expect(find.byKey(const Key('open_tajweed')), findsNothing);
      expect(find.text('درس q_10'), findsOneWidget);
    });

    testWidgets('its own screen: its title on top and its lessons', (t) async {
      final band = bandForAge(12);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(12)),
          sectionLessonsProvider((section: SectionIds.tajweed, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.tajweed, band, 'tj_1')]),
        ],
        child: const MaterialApp(
            home: SectionScreen(sectionId: SectionIds.tajweed)),
      ));
      await t.pumpAndSettle();
      expect(find.text('أحكام التجويد'), findsOneWidget);
      expect(find.text('درس tj_1'), findsOneWidget);
      expect(find.text('قريبًا إن شاء الله'), findsNothing);
    });
  });
}
