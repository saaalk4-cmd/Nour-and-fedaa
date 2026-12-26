import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/tafsir.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/home/sections.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:buraq/features/lesson/meanings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// «وقفات تدبّر»: معنى الآية من التفسير الميسّر تحت شرحها، ومسودات دروس السور
/// القصيرة (ورقة المراجعة 15)، ومدخلها في «قرآني» بعد أن يعتمدها المراجع.
List<Map<String, dynamic>> _fixture(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>();

class _FakeSource implements QuranSource {
  @override
  Future<Surah> surah(int n) async =>
      parseSurah(n, _fixture(n), fatiha: n == 1 ? null : _fixture(1));
}

class _FakePlayer implements QuranPlayer {
  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {}

  @override
  Future<void> stop() async {}
}

SurahMeanings _tafsir(int n) => SurahMeanings.fromJsonString(
    File('assets/content/tafsir/$n.json').readAsStringSync());

void main() {
  group('the meaning under an ayah', () {
    final ok = {
      'type': 'ayah',
      'surah': 112,
      'ayah': 2,
      'words': [1],
      'prompt': 'شرح',
      'meaning': true,
    };

    test('only an ayah step shows a meaning', () {
      expect(LessonStep.fromJson(ok).meaning, isTrue);
      expect(LessonStep.fromJson({...ok}..remove('meaning')).meaning, isFalse);
      expect(LessonStep.fromJson({...ok, 'meaning': false}).meaning, isFalse);
      for (final bad in [
        {...ok, 'meaning': 'نعم'},
        // السؤال على آية لا يعرض معناها: المعنى يكشف الإجابة.
        {
          'type': 'choose',
          'question': 'س',
          'options': ['أ', 'ب'],
          'surah': 112,
          'ayah': 2,
          'words': [1],
          'meaning': true,
        },
        {'type': 'read', 'prompt': 'نص', 'meaning': true},
      ]) {
        expect(() => LessonStep.fromJson(bad), throwsFormatException,
            reason: '$bad');
      }
    });

    test('a meaning that explains ayat together names them', () {
      const m = SurahMeanings(
          surah: 103, source: 'التفسير الميسّر', meanings: ['أ', 'أ', 'ب']);
      expect(m.groupOf(1), (1, 2));
      expect(m.groupOf(2), (1, 2));
      expect(m.groupOf(3), (3, 3));
      expect(m.groupOf(9), (9, 9));
      expect(meaningTitle(3, 3), 'معناها في التفسير الميسّر');
      expect(meaningTitle(1, 2), 'معنى الآيتين 1 و2 في التفسير الميسّر');
      expect(meaningTitle(5, 8), 'معنى الآيات 5–8 في التفسير الميسّر');
      // كما في ملفات التفسير نفسها.
      expect(_tafsir(103).groupOf(2), (1, 2));
      expect(_tafsir(102).groupOf(8), (5, 8));
      expect(_tafsir(112).groupOf(2), (2, 2));
    });

    Future<void> showStep(WidgetTester t, Map<String, dynamic> step,
        FutureOr<SurahMeanings> m) async {
      final lesson = Lesson.fromJson({
        'id': 'td',
        'title': 'درس',
        'band': 'nashia',
        'section': 'tadabbur',
        'source_type': 'scholars',
        'steps': [
          step,
          {'type': 'reward', 'stars': 3},
        ],
      });
      final router = GoRouter(routes: [
        GoRoute(
            path: '/', builder: (_, __) => const LessonScreen(lessonId: 'td')),
      ]);
      await t.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          lessonProvider('td').overrideWith((_) async => lesson),
          quranSourceProvider.overrideWithValue(_FakeSource()),
          quranPlayerProvider.overrideWithValue(_FakePlayer()),
          meaningsProvider(112).overrideWith((_) async => m),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      if (m is SurahMeanings) {
        await t.pumpAndSettle();
      } else {
        // دائرة الانتظار تدور ولا تهدأ.
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(seconds: 5));
        }
      }
    }

    testWidgets('the meaning comes with its ayah', (t) async {
      final arrives = Completer<SurahMeanings>();
      await showStep(t, ok, arrives.future);
      final explain = find.byKey(const Key('ayah_explain'));
      expect(explain, findsNothing);
      arrives.complete(_tafsir(112));
      await t.pumpAndSettle();
      expect(explain, findsOneWidget);
      expect(find.byKey(const Key('tafsir_meaning')), findsOneWidget);
    });

    testWidgets('the Muyassar text and its source under the explanation',
        (t) async {
      final m = _tafsir(112);
      await showStep(t, ok, m);
      expect(find.byKey(const Key('ayah_explain')), findsOneWidget);
      expect(find.byKey(const Key('tafsir_meaning')), findsOneWidget);
      expect(find.text('معناها في التفسير الميسّر'), findsOneWidget);
      expect(find.text(m.of(2)!), findsOneWidget);
      expect(find.text(m.source), findsOneWidget);
    });

    testWidgets('a grouped meaning says which ayat it explains', (t) async {
      await showStep(
          t,
          {
            ...ok,
            'ayah': 3,
            'words': [1]
          },
          const SurahMeanings(
              surah: 112,
              source: 'التفسير الميسّر',
              meanings: ['أ', 'ب', 'ب', 'ج']));
      expect(find.text('معنى الآيتين 2 و3 في التفسير الميسّر'), findsOneWidget);
      expect(find.byKey(const Key('tafsir_meaning_text')), findsOneWidget);
      expect(find.text('ب'), findsOneWidget);
    });

    testWidgets('without the flag the ayah stays as in tajweed and fiqh',
        (t) async {
      await showStep(t, {...ok}..remove('meaning'), _tafsir(112));
      expect(find.byKey(const Key('ayah_explain')), findsOneWidget);
      expect(find.byKey(const Key('tafsir_meaning')), findsNothing);
    });
  });

  group('«وقفات تدبّر»: lessons approved in review sheet 15', () {
    final files = Directory('assets/content/lessons')
        .listSync()
        .whereType<File>()
        .where((f) =>
            f.uri.pathSegments.last.startsWith('td_') &&
            f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    Map<String, dynamic> read(File f) =>
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;

    test('ten approved lessons per band, no drafts left, each a valid lesson',
        () {
      final ids = [for (final f in files) read(f)['id']];
      expect(ids, [
        for (final p in ['m', 'n'])
          for (var i = 1; i <= 10; i++)
            'td_${p}_${i.toString().padLeft(2, '0')}',
      ]);
      // انتقلت من content/drafts/tadabbur بعد موافقة المراجع، فلا مسودة باقية.
      final left = Directory('content/drafts/tadabbur');
      expect(
          left.existsSync() &&
              left.listSync().any((f) => f.path.endsWith('.json')),
          isFalse);
      final quranMarks = RegExp('[ٱۖ-ۭ]');
      for (final f in files) {
        final j = read(f);
        final l = Lesson.fromJsonString(f.readAsStringSync());
        // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 15، 23 ديسمبر 2026).
        expect(j['content_verified'], isTrue, reason: l.id);
        expect(l.section, SectionIds.tadabbur);
        expect(l.level, 1);
        expect(l.sourceType, 'scholars');
        expect(l.sourceNote, isNot(contains('مسودة')));
        expect(l.sourceNote, contains('ورقة المراجعة 15'));
        expect(l.sourceNote, contains('التفسير الميسّر'));
        expect(l.steps.last.type, StepType.reward);
        // كل آية بمعناها من ملف التفسير، ولا يتكرر معنى واحد في الدرس.
        final ayat = l.steps.where((s) => s.type == StepType.ayah).toList();
        expect(ayat, isNotEmpty, reason: l.id);
        final groups = <String>{};
        for (final s in ayat) {
          expect(s.meaning, isTrue, reason: '${l.id} ${s.surah}:${s.ayah}');
          final m = _tafsir(s.surah);
          expect(m.of(s.ayah), isNotNull, reason: '${l.id} ${s.surah}');
          expect(groups.add('${s.surah} ${m.groupOf(s.ayah)}'), isTrue,
              reason: '${l.id} ${s.surah}:${s.ayah}');
        }
        for (final s in (j['steps'] as List).cast<Map<String, dynamic>>()) {
          if (s.containsKey('ayah')) {
            expect(s['check'], isA<List>(), reason: '${l.id} $s');
          }
        }
        for (final s in l.steps) {
          for (final text in [
            s.prompt,
            s.question,
            ...s.options,
            ...s.items,
            for (final p in s.pairs) ...[p.$1, p.$2],
            s.tip,
          ]) {
            if (text == null) continue;
            expect(quranMarks.hasMatch(text), isFalse,
                reason: '${l.id}: $text');
          }
          if (s.type == StepType.choose) {
            expect(s.tip, isNotNull, reason: '${l.id}: ${s.question}');
            expect(s.tip!.length, lessThanOrEqualTo(90), reason: s.tip);
            for (final o in s.options) {
              expect(o.length, lessThanOrEqualTo(30), reason: o);
            }
          }
        }
      }
    });

    test('the same lesson for 8-11 and 12-14', () {
      for (final f in files.where((f) => f.path.contains('td_n_'))) {
        final n = read(f);
        final m = read(File(f.path.replaceFirst('td_n_', 'td_m_')));
        expect(m['band'], 'murahiqun');
        for (final k in n.keys.where((k) => k != 'id' && k != 'band')) {
          expect(jsonEncode(m[k]), jsonEncode(n[k]), reason: '${n['id']} $k');
        }
      }
    });

    test('the right answer is not always the first option', () {
      final at = <int, int>{};
      for (final f in files.where((f) => f.path.contains('td_n_'))) {
        for (final s in Lesson.fromJsonString(f.readAsStringSync())
            .steps
            .where((s) => s.type == StepType.choose)) {
          at[s.answer] = (at[s.answer] ?? 0) + 1;
        }
      }
      final total = at.values.fold<int>(0, (a, b) => a + b);
      expect(at.keys.toSet(), {0, 1, 2});
      expect(at[0]! * 2, lessThan(total), reason: '$at');
    });

    test('the app lists them in «وقفات تدبّر» for 8-14 only', () async {
      final repo = LessonRepository();
      for (final (band, p) in [
        (AgeBand.nashia, 'n'),
        (AgeBand.murahiqun, 'm'),
      ]) {
        final ls = await repo.bySection(SectionIds.tadabbur, band);
        expect([
          for (final l in ls) l.id
        ], [
          for (var i = 1; i <= 10; i++)
            'td_${p}_${i.toString().padLeft(2, '0')}',
        ]);
        expect(ls.first.title, 'سورة الفاتحة');
        expect(ls.last.title, 'سورة الضحى');
      }
      for (final band in [AgeBand.buraem, AgeBand.atfal]) {
        expect(await repo.bySection(SectionIds.tadabbur, band), isEmpty);
      }
    });
  });

  group('tadabbur entry in the quran section', () {
    Lesson lessonFor(String section, AgeBand band, String id) =>
        Lesson.fromJson({
          'id': id,
          'title': 'درس $id',
          'icon': '💡',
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
        {required int tadabbur}) async {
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
        key: ValueKey('$age-$tadabbur'),
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(age)),
          sectionLessonsProvider((section: SectionIds.quran, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.quran, band, 'q_$age')]),
          sectionLessonsProvider((section: SectionIds.tajweed, band: band))
              .overrideWith((_) async => const <Lesson>[]),
          sectionLessonsProvider((section: SectionIds.tadabbur, band: band))
              .overrideWith((_) async => [
                    for (var i = 1; i <= tadabbur; i++)
                      lessonFor(SectionIds.tadabbur, band, 'td_$i'),
                  ]),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    test('a sub-section of «قرآني», never a tile on the homes', () {
      final s = findSection(SectionIds.tadabbur)!;
      expect(s.title, 'وقفات تدبّر');
      expect(s.parent, SectionIds.quran);
      expect(
          appSections.map((s) => s.id), isNot(contains(SectionIds.tadabbur)));
      expect(SectionIds.all, isNot(contains(SectionIds.tadabbur)));
      expect(subSectionsOf(SectionIds.quran).map((s) => s.id),
          contains(SectionIds.tadabbur));
      expect(subSectionsOf(SectionIds.prayer).map((s) => s.id),
          isNot(contains(SectionIds.tadabbur)));
    });

    testWidgets('ages 8 to 14 see it once its lessons are in the app',
        (t) async {
      for (final age in [7, 10, 13]) {
        await showQuran(t, age, tadabbur: 10);
        final tile = find.byKey(const Key('open_tadabbur'));
        if (bandForAge(age) == AgeBand.atfal) {
          expect(tile, findsNothing, reason: 'age $age');
          continue;
        }
        expect(tile, findsOneWidget, reason: 'age $age');
        expect(find.text('وقفات تدبّر'), findsOneWidget);
        expect(find.text('10 دروس'), findsOneWidget);
        expect(find.text('درس q_$age'), findsOneWidget);
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(find.text('section tadabbur'), findsOneWidget);
      }
    });

    testWidgets('no approved lessons yet, no tile', (t) async {
      await showQuran(t, 10, tadabbur: 0);
      expect(find.byKey(const Key('open_tadabbur')), findsNothing);
      expect(find.text('درس q_10'), findsOneWidget);
    });

    testWidgets('its own screen: its title on top and its lessons', (t) async {
      final band = bandForAge(12);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(12)),
          sectionLessonsProvider((section: SectionIds.tadabbur, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.tadabbur, band, 'td_1')]),
        ],
        child: const MaterialApp(
            home: SectionScreen(sectionId: SectionIds.tadabbur)),
      ));
      await t.pumpAndSettle();
      expect(find.text('وقفات تدبّر'), findsOneWidget);
      expect(find.text('درس td_1'), findsOneWidget);
      expect(find.text('قريبًا إن شاء الله'), findsNothing);
    });
  });
}
