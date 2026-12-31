import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/widgets/emoji3d.dart';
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
import 'package:buraq/features/lesson/lesson_backdrop.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:buraq/features/lesson/meanings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// «أسماء الله الحسنى»: معنى آية مفردة من سورة لا تُحفظ معانيها كلها في
/// التطبيق، ومسودات الدروس (ورقة المراجعة 17)، ومدخلها في «ما لا يسع الطفل
/// جهله» بعد أن يعتمدها المراجع.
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

const _verses = VerseMeanings(source: 'مصدر المعنى', meanings: [
  (surah: 55, first: 1, last: 2, text: 'معنى الآيتين معًا'),
  (surah: 112, first: 2, last: 2, text: 'معنى آية وحدها'),
]);

void main() {
  group('the meaning of a single verse', () {
    test('it names the verses it explains, and its source', () {
      expect(_verses.of(55, 1), (
        first: 1,
        last: 2,
        text: 'معنى الآيتين معًا',
        source: 'مصدر المعنى',
      ));
      expect(_verses.of(55, 2), _verses.of(55, 1));
      expect(_verses.of(55, 3), isNull);
      expect(_verses.of(54, 1), isNull);
      expect(_verses.of(112, 2)?.text, 'معنى آية وحدها');
    });

    test('a surah kept whole answers for a verse in the same way', () {
      const m = SurahMeanings(
          surah: 103, source: 'مصدر المعنى', meanings: ['أ', 'أ', 'ب']);
      expect(m.tafsirOf(2), (
        first: 1,
        last: 2,
        text: 'أ',
        source: 'مصدر المعنى',
      ));
      expect(m.tafsirOf(3)?.first, 3);
      expect(m.tafsirOf(4), isNull);
    });

    test('a file with a hole in it is refused', () {
      final ok = {
        'source': 'التفسير الميسّر',
        'meanings': [
          {'surah': 55, 'first': 1, 'last': 2, 'text': 'نص'},
        ],
      };
      expect(VerseMeanings.fromJson(ok).of(55, 2)?.source, 'التفسير الميسّر');
      for (final bad in [
        {...ok}..remove('source'),
        {...ok, 'source': ''},
        {...ok, 'meanings': <Object>[]},
        {
          ...ok,
          'meanings': [
            {'surah': 55, 'first': 1, 'last': 2, 'text': ' '},
          ],
        },
        {
          ...ok,
          'meanings': [
            {'surah': 55, 'first': 2, 'last': 1, 'text': 'نص'},
          ],
        },
      ]) {
        expect(() => VerseMeanings.fromJson(bad), throwsFormatException,
            reason: '$bad');
      }
    });

    test('the surah kept whole comes first, then the single verses', () async {
      final app = ProviderContainer(overrides: [
        meaningsProvider(112).overrideWith((_) async => const SurahMeanings(
            surah: 112, source: 'السورة', meanings: ['1', '2', '3', '4'])),
        meaningsProvider(55).overrideWith((_) async => null),
        verseMeaningsProvider.overrideWith((_) async => _verses),
      ]);
      addTearDown(app.dispose);
      Future<AyahTafsir?> of(int surah, int ayah) =>
          app.read(ayahMeaningProvider((surah: surah, ayah: ayah)).future);
      expect((await of(112, 2))?.source, 'السورة');
      expect((await of(55, 2))?.text, 'معنى الآيتين معًا');
      expect(await of(55, 3), isNull);
    });

    testWidgets('the app keeps the single verses in a file of their own',
        (t) async {
      final assets = Platform.environment['UNIT_TEST_ASSETS']!;
      var kept = true;
      t.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets',
          (message) async {
        final name = utf8.decode(message!.buffer.asUint8List());
        if (kept && name == 'assets/content/tafsir/ayat.json') {
          return ByteData.sublistView(utf8.encode(jsonEncode({
            'source': 'التفسير الميسّر',
            'meanings': [
              {'surah': 55, 'first': 1, 'last': 2, 'text': 'نص'},
            ],
          })));
        }
        final file = File('$assets/$name');
        return file.existsSync()
            ? ByteData.sublistView(file.readAsBytesSync())
            : null;
      });
      rootBundle.evict('assets/content/tafsir/ayat.json');
      addTearDown(() {
        kept = false;
        rootBundle.evict('assets/content/tafsir/ayat.json');
      });
      final app = ProviderContainer();
      addTearDown(app.dispose);
      final m = await t.runAsync(
          () => app.read(ayahMeaningProvider((surah: 55, ayah: 1)).future));
      expect(m?.text, 'نص');
      expect(m?.last, 2);
    });

    Future<void> showStep(
        WidgetTester t, FutureOr<VerseMeanings?> verses) async {
      final lesson = Lesson.fromJson({
        'id': 'as',
        'title': 'درس',
        'band': 'nashia',
        'section': 'asma',
        'source_type': 'scholars',
        'steps': [
          {
            'type': 'ayah',
            'surah': 112,
            'ayah': 2,
            'words': [1],
            'prompt': 'شرح',
            'meaning': true,
          },
          {'type': 'reward', 'stars': 3},
        ],
      });
      final router = GoRouter(routes: [
        GoRoute(
            path: '/', builder: (_, __) => const LessonScreen(lessonId: 'as')),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [
          lessonProvider('as').overrideWith((_) async => lesson),
          quranSourceProvider.overrideWithValue(_FakeSource()),
          quranPlayerProvider.overrideWithValue(_FakePlayer()),
          // سورة لا تُحفظ معانيها كلها في التطبيق.
          meaningsProvider(112).overrideWith((_) async => null),
          verseMeaningsProvider.overrideWith((_) async => verses),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      // دائرة الانتظار تدور ولا تهدأ.
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(seconds: 5));
      }
    }

    testWidgets('it stands under its verse, and comes with it', (t) async {
      final arrives = Completer<VerseMeanings>();
      await showStep(t, arrives.future);
      expect(find.byKey(const Key('ayah_explain')), findsNothing);
      arrives.complete(_verses);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ayah_explain')), findsOneWidget);
      expect(find.text('معناها في التفسير الميسّر'), findsOneWidget);
      expect(find.text('معنى آية وحدها'), findsOneWidget);
      expect(find.text('مصدر المعنى'), findsOneWidget);
    });

    testWidgets('no meaning kept, no empty card', (t) async {
      await showStep(t, null);
      expect(find.byKey(const Key('ayah_explain')), findsOneWidget);
      expect(find.byKey(const Key('tafsir_meaning')), findsNothing);
    });
  });

  group('the lessons approved in review sheet 17', () {
    const folder = 'assets/content/lessons';
    final files = [
      for (final f in Directory(folder).listSync().whereType<File>())
        if (f.uri.pathSegments.last.startsWith('as_')) f
    ]..sort((a, b) => a.path.compareTo(b.path));
    Map<String, dynamic> read(File f) =>
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    final lessons = [
      for (final f in files) Lesson.fromJsonString(f.readAsStringSync())
    ];
    final verses = VerseMeanings.fromJsonString(
        File('assets/content/tafsir/ayat.json').readAsStringSync());

    /// المعنى كما يعرضه التطبيق: من ملف السورة، وإلا فمن الآيات المفردة.
    AyahTafsir? meaningOf(int surah, int ayah) {
      final whole = File('assets/content/tafsir/$surah.json');
      return whole.existsSync()
          ? SurahMeanings.fromJsonString(whole.readAsStringSync())
              .tafsirOf(ayah)
          : verses.of(surah, ayah);
    }

    test('twelve approved lessons for each age, and no drafts left', () {
      expect([
        for (final l in lessons) l.id
      ], [
        for (final p in ['m', 'n'])
          for (var i = 1; i <= 12; i++) 'as_${p}_${'$i'.padLeft(2, '0')}',
      ]);
      // انتقلت من content/drafts/asma بعد موافقة المراجع، فلا مسودة باقية.
      final left = Directory('content/drafts/asma');
      expect(left.existsSync() && left.listSync().isNotEmpty, isFalse);
      for (final f in files) {
        final j = read(f);
        // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 17، 31 ديسمبر 2026).
        expect(j['content_verified'], isTrue, reason: f.path);
        expect(j['source_note'], isNot(contains('مسودة')));
        expect(j['source_note'], contains('ورقة المراجعة 17'));
        expect(j['source_note'], contains('التفسير الميسّر'));
      }
    });

    test('the app lists them in «أسماء الله الحسنى» for 8-14 only', () async {
      final repo = LessonRepository();
      for (final (band, p) in [
        (AgeBand.nashia, 'n'),
        (AgeBand.murahiqun, 'm'),
      ]) {
        final ls = await repo.bySection(SectionIds.asma, band);
        expect([
          for (final l in ls) l.id
        ], [
          for (var i = 1; i <= 12; i++) 'as_${p}_${'$i'.padLeft(2, '0')}',
        ]);
      }
      for (final band in [AgeBand.buraem, AgeBand.atfal]) {
        expect(await repo.bySection(SectionIds.asma, band), isEmpty);
      }
    });

    test('each is a lesson the app can show', () {
      final quranMarks = RegExp('[ٱۖ-ۭ]');
      for (final l in lessons) {
        expect(l.section, SectionIds.asma);
        expect(l.level, 1);
        expect(l.sourceType, 'scholars');
        expect(l.steps.last.type, StepType.reward);
        expect(emojiAsset(l.icon!), isNotNull, reason: l.icon);
        for (final s in l.steps) {
          for (final text in [
            s.prompt,
            s.question,
            s.tip,
            ...s.options,
            for (final (a, b) in s.pairs) ...[a, b],
          ]) {
            // نص المصحف بالمرجع فقط، لا يُكتب بيد أحد.
            expect(quranMarks.hasMatch(text ?? ''), isFalse,
                reason: '${l.id}: $text');
          }
          if (s.type == StepType.choose) {
            expect(s.tip, isNotNull, reason: '${l.id}: ${s.question}');
            if (s.prompt case final sign?) {
              expect(emojiAsset(sign), isNotNull, reason: '${l.id}: $sign');
            }
          }
          if (s.type == StepType.hadith) {
            expect(File('assets/content/hadith/${s.hadith}.json').existsSync(),
                isTrue,
                reason: l.id);
          }
        }
      }
    });

    test('every verse stands with its own meaning from the tafsir', () {
      for (final l in lessons) {
        final seen = <AyahTafsir>{};
        final ayat = l.steps.where((s) => s.type == StepType.ayah);
        expect(ayat, isNotEmpty, reason: l.id);
        for (final s in ayat) {
          final where = '${l.id} ${s.surah}:${s.ayah}';
          expect(s.meaning, isTrue, reason: where);
          final m = meaningOf(s.surah, s.ayah);
          expect(m?.source, contains('التفسير الميسّر'), reason: where);
          expect(seen.add(m!), isTrue, reason: 'المعنى تكرر: $where');
        }
      }
    });

    test('a name of Allah is never a wrong option', () {
      final names = {
        for (final l in lessons.where((l) => !l.id.endsWith('_01')))
          ...l.title.split(' ')
      };
      expect(names, hasLength(25));
      for (final l in lessons) {
        for (final s in l.steps.where((s) => s.type == StepType.choose)) {
          for (final (i, o) in s.options.indexed) {
            if (i == s.answer) continue;
            for (final n in names) {
              expect(o, isNot(contains(n)), reason: '${l.id}: ${s.question}');
            }
          }
        }
      }
    });

    test('the same lesson for 8-11 and 12-14', () {
      for (final f in files.where((f) => f.path.contains('as_n_'))) {
        final n = read(f);
        final m = read(File(f.path.replaceFirst('as_n_', 'as_m_')));
        expect((n['band'], m['band']), ('nashia', 'murahiqun'));
        for (final k in n.keys.where((k) => k != 'id' && k != 'band')) {
          expect(jsonEncode(m[k]), jsonEncode(n[k]), reason: '${n['id']} $k');
        }
      }
    });

    test('the right answer is not always the first option', () {
      final at = <int, int>{};
      for (final l in lessons.where((l) => l.band == AgeBand.nashia)) {
        for (final s in l.steps.where((s) => s.type == StepType.choose)) {
          at.update(s.answer, (n) => n + 1, ifAbsent: () => 1);
        }
      }
      expect(at.keys.toSet(), {0, 1, 2});
      expect(at[0]! * 2, lessThan(at.values.fold<int>(0, (a, b) => a + b)),
          reason: '$at');
    });
  });

  group('its entry in «ما لا يسع الطفل جهله»', () {
    Lesson lessonFor(String section, AgeBand band, String id) =>
        Lesson.fromJson({
          'id': id,
          'title': 'درس $id',
          'icon': '🌙',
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

    Future<void> show(WidgetTester t, int age, String section,
        {required int asma}) async {
      final band = bandForAge(age);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/', builder: (_, __) => SectionScreen(sectionId: section)),
        GoRoute(
            path: '/section/:id',
            builder: (_, s) =>
                Scaffold(body: Text('section ${s.pathParameters['id']}'))),
      ]);
      await t.pumpWidget(ProviderScope(
        key: ValueKey('$section-$age-$asma'),
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(age)),
          for (final own in [SectionIds.aqeedah, SectionIds.quran])
            sectionLessonsProvider((section: own, band: band))
                .overrideWith((_) async => [lessonFor(own, band, own)]),
          for (final other in [SectionIds.tajweed, SectionIds.tadabbur])
            sectionLessonsProvider((section: other, band: band))
                .overrideWith((_) async => const <Lesson>[]),
          sectionLessonsProvider((section: SectionIds.asma, band: band))
              .overrideWith((_) async => [
                    for (var i = 1; i <= asma; i++)
                      lessonFor(SectionIds.asma, band, 'as_$i'),
                  ]),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    test('a sub-section, never a tile on the homes', () {
      final s = findSection(SectionIds.asma)!;
      expect(s.title, 'أسماء الله الحسنى');
      expect(s.parent, SectionIds.aqeedah);
      expect(appSections.map((s) => s.id), isNot(contains(SectionIds.asma)));
      expect(SectionIds.all, isNot(contains(SectionIds.asma)));
      expect(subSectionsOf(SectionIds.aqeedah).map((s) => s.id),
          [SectionIds.asma]);
    });

    test('its lessons stand on the picture of the section they open from', () {
      for (final source in ['scholars', 'quran', 'sahih_sunnah']) {
        expect(lessonArt(section: SectionIds.asma, sourceType: source),
            lessonArt(section: SectionIds.aqeedah),
            reason: source);
      }
    });

    testWidgets('ages 8 to 14 see it once its lessons are in the app',
        (t) async {
      for (final age in [7, 10, 13]) {
        await show(t, age, SectionIds.aqeedah, asma: 12);
        expect(find.text('درس aqeedah'), findsOneWidget);
        final tile = find.byKey(const Key('open_asma'));
        if (bandForAge(age) == AgeBand.atfal) {
          expect(tile, findsNothing, reason: 'age $age');
          continue;
        }
        expect(tile, findsOneWidget, reason: 'age $age');
        expect(find.text('أسماء الله الحسنى'), findsOneWidget);
        expect(find.text('12 درسًا'), findsOneWidget);
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(find.text('section asma'), findsOneWidget);
      }
    });

    testWidgets('not before, and not in another section', (t) async {
      await show(t, 10, SectionIds.aqeedah, asma: 0);
      expect(find.text('درس aqeedah'), findsOneWidget);
      expect(find.byKey(const Key('open_asma')), findsNothing);
      await show(t, 10, SectionIds.quran, asma: 12);
      expect(find.text('درس quran'), findsOneWidget);
      expect(find.byKey(const Key('open_asma')), findsNothing);
    });

    testWidgets('its own screen: its title on top and its lessons', (t) async {
      await show(t, 12, SectionIds.asma, asma: 1);
      expect(find.text('أسماء الله الحسنى'), findsOneWidget);
      expect(find.text('درس as_1'), findsOneWidget);
      expect(find.text('قريبًا إن شاء الله'), findsNothing);
    });
  });
}
