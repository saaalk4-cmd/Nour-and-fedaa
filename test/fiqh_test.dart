import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/home/section_screen.dart';
import 'package:buraq/features/home/sections.dart';
import 'package:buraq/features/lesson/ayah_steps.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// «فقه عباداتي»: مقطع الآية دليلًا (span)، ودروس الأحكام المتفق عليها التي
/// اعتمدها المراجع الشرعي (ورقة المراجعة 13)، ومدخلها في «صلاتي».
List<Map<String, dynamic>> _fixture(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>();

/// الإخلاص من ملف المصدر المحفوظ للاختبار (لا نص يُكتب يدويًا).
Surah _ikhlas() => parseSurah(112, _fixture(112), fatiha: _fixture(1));

class _FakeSource implements QuranSource {
  @override
  Future<Surah> surah(int n) async =>
      parseSurah(n, _fixture(n), fatiha: n == 1 ? null : _fixture(1));
}

class _FakePlayer implements QuranPlayer {
  final played = <String>[];
  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    played.addAll(urls);
  }

  @override
  Future<void> stop() async {}
}

const _nbsp = ' ';

void main() {
  group('ayah excerpt (span)', () {
    LessonStep parse(Map<String, dynamic> j) => LessonStep.fromJson(j);
    final ok = {
      'type': 'ayah',
      'surah': 112,
      'ayah': 4,
      'words': [1, 2],
      'span': [1, 3],
      'prompt': 'شرح',
    };

    test('an excerpt keeps its first and last word', () {
      expect(parse(ok).span, (1, 3));
      expect(parse({...ok}..remove('span')).span, isNull);
      expect(
          parse({
            'type': 'choose',
            'question': 'س',
            'options': ['أ', 'ب'],
            'surah': 112,
            'ayah': 4,
            'words': [2],
            'span': [2, 4],
          }).span,
          (2, 4));
    });

    test('bad excerpts are rejected', () {
      for (final bad in [
        {
          ...ok,
          'span': [3, 1]
        },
        {
          ...ok,
          'span': [-1, 3]
        },
        {
          ...ok,
          'span': [1]
        },
        {...ok, 'span': 'كل الآية'},
        // الكلمات الملوّنة خارج المقطع.
        {
          ...ok,
          'span': [2, 3]
        },
        // مقطع بلا آية.
        {
          'type': 'choose',
          'question': 'س',
          'options': ['أ', 'ب'],
          'span': [0, 1],
        },
      ]) {
        expect(() => parse(bad), throwsFormatException, reason: '$bad');
      }
    });

    String plain(TextSpan s) =>
        s.children!.cast<TextSpan>().map((c) => c.text).join();
    List<String?> marked(TextSpan s) => [
          for (final c in s.children!.cast<TextSpan>())
            if (c.style?.backgroundColor == kAyahMarkBackground) c.text
        ];

    test('only the excerpt is shown, «…» where words are left out', () {
      final a = _ikhlas().ayahs[3];
      final w = a.text.split(' ');
      expect(w, hasLength(5));
      // من وسط الآية: «…» في أولها وآخرها، ولا رقم آية.
      final mid = ayahSpan(a, [1, 2], span: (1, 3));
      expect(plain(mid), '…$_nbsp${w[1]} ${w[2]} ${w[3]}$_nbsp…');
      expect(marked(mid), [w[1], ' ', w[2]]);
      // من أول الآية: «…» في آخرها فقط.
      expect(plain(ayahSpan(a, [0], span: (0, 1))), '${w[0]} ${w[1]}$_nbsp…');
      // إلى آخر الآية: رقمها بعد المقطع كالعادة.
      expect(plain(ayahSpan(a, [4], span: (3, 4))),
          '…$_nbsp${w[3]} ${w[4]}$_nbsp﴿4﴾');
      // بلا مقطع: الآية كاملة ورقمها.
      expect(plain(ayahSpan(a, [1])), '${a.text}$_nbsp﴿4﴾');
      // مقطع لا يطابق نص المصدر: تظهر الآية كاملة بدل نص ناقص.
      expect(plain(ayahSpan(a, [1], span: (1, 9))), '${a.text}$_nbsp﴿4﴾');
    });

    testWidgets('the card says «من الآية» for an excerpt', (t) async {
      final lesson = Lesson.fromJson({
        'id': 'fq',
        'title': 'درس',
        'band': 'nashia',
        'section': 'fiqh',
        'source_type': 'scholars',
        'steps': [
          ok,
          {'type': 'reward', 'stars': 3},
        ],
      });
      final player = _FakePlayer();
      final router = GoRouter(routes: [
        GoRoute(
            path: '/', builder: (_, __) => const LessonScreen(lessonId: 'fq')),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [
          lessonProvider('fq').overrideWith((_) async => lesson),
          quranSourceProvider.overrideWithValue(_FakeSource()),
          quranPlayerProvider.overrideWithValue(player),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await t.pumpAndSettle();
      expect(find.textContaining('من الآية 4'), findsOneWidget);
      // التلاوة للآية كاملة.
      await t.tap(find.byKey(const Key('ayah_play')));
      await t.pumpAndSettle();
      expect(player.played, [_ikhlas().ayahs[3].audioUrl]);
    });
  });

  group('fiqh lessons', () {
    final files = Directory('assets/content/lessons')
        .listSync()
        .whereType<File>()
        .where((f) =>
            f.uri.pathSegments.last.startsWith('fq_') &&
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
        // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 13، 18 ديسمبر 2026).
        expect(j['content_verified'], isTrue, reason: f.path);
        expect(l.section, SectionIds.fiqh);
        expect(l.sourceType, 'scholars');
        expect(l.sourceNote, contains('ورقة المراجعة 13'));
        expect(l.sourceNote, isNot(contains('مسودة')));
        expect(l.sourceNote, contains('متفق عليها'));
        expect(l.steps.last.type, StepType.reward);
        bands[l.band.name] = (bands[l.band.name] ?? 0) + 1;
        for (final s in (j['steps'] as List).cast<Map<String, dynamic>>()) {
          if (s.containsKey('ayah')) {
            expect(s['check'], isA<List>(), reason: '${l.id} $s');
          }
        }
        // كل حديث من الملفات المحلية (نصه هناك حرفيًا).
        for (final s in l.steps.where((s) => s.type == StepType.hadith)) {
          expect(File('assets/content/hadith/${s.hadith}.json').existsSync(),
              isTrue,
              reason: '${l.id} ${s.hadith}');
        }
      }
      expect(bands, {'nashia': 10, 'murahiqun': 10});
    });

    test('the same lesson for 8-10 and 11-14', () {
      for (final f in files.where((f) => f.path.contains('fq_n_'))) {
        final n = read(f);
        final m = read(File(f.path.replaceFirst('fq_n_', 'fq_m_')));
        expect(m['band'], 'murahiqun');
        for (final k in n.keys.where((k) => k != 'id' && k != 'band')) {
          expect(jsonEncode(m[k]), jsonEncode(n[k]), reason: '${n['id']} $k');
        }
      }
    });

    test('evidence from the Quran by reference; no Quran text is typed', () {
      final quranMarks = RegExp('[ٱۖ-ۭ]');
      for (final f in files) {
        final l = Lesson.fromJsonString(f.readAsStringSync());
        expect(l.steps.where((s) => s.ayah > 0), isNotEmpty, reason: l.id);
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
          // آية الوضوء (المائدة 6) طويلة: تُعرض مقطعًا دائمًا.
          if (s.surah == 5 && s.ayah == 6) {
            expect(s.span, isNotNull, reason: l.id);
          }
        }
      }
    });
  });

  group('«فقه عباداتي 2»: drafts waiting for review sheet 14', () {
    final drafts = Directory('content/drafts/fiqh')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    Map<String, dynamic> read(File f) =>
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;

    test('ten hidden drafts per band, outside the app, each a valid lesson',
        () {
      final ids = [for (final f in drafts) read(f)['id']];
      expect(ids, [
        for (final p in ['m', 'n'])
          for (var i = 11; i <= 20; i++) 'fq_${p}_$i',
      ]);
      for (final f in drafts) {
        final j = read(f);
        final l = Lesson.fromJsonString(f.readAsStringSync());
        // مسودة لم يراجعها الشيخ بعد: لا تصل للأطفال، ولا ملف لها في التطبيق.
        expect(j['content_verified'], isFalse, reason: l.id);
        expect(
            File('assets/content/lessons/${l.id}.json').existsSync(), isFalse,
            reason: l.id);
        expect(l.section, SectionIds.fiqh);
        expect(l.level, 2);
        expect(l.sourceType, 'scholars');
        expect(l.sourceNote, contains('مسودة'));
        expect(l.sourceNote, contains('ورقة المراجعة 14'));
        expect(l.sourceNote, contains('متفق عليها'));
        expect(l.steps.last.type, StepType.reward);
        expect(l.steps.where((s) => s.ayah > 0), isNotEmpty, reason: l.id);
        for (final s in (j['steps'] as List).cast<Map<String, dynamic>>()) {
          if (s.containsKey('ayah')) {
            expect(s['check'], isA<List>(), reason: '${l.id} $s');
          }
        }
        for (final s in l.steps.where((s) => s.type == StepType.hadith)) {
          expect(File('assets/content/hadith/${s.hadith}.json').existsSync(),
              isTrue,
              reason: '${l.id} ${s.hadith}');
        }
        final quranMarks = RegExp('[ٱۖ-ۭ]');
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
          if (s.tip != null) {
            expect(s.tip!.length, lessThanOrEqualTo(90), reason: s.tip);
          }
        }
      }
    });

    test('the same draft for 8-10 and 11-14', () {
      for (final f in drafts.where((f) => f.path.contains('fq_n_'))) {
        final n = read(f);
        final m = read(File(f.path.replaceFirst('fq_n_', 'fq_m_')));
        expect(m['band'], 'murahiqun');
        for (final k in n.keys.where((k) => k != 'id' && k != 'band')) {
          expect(jsonEncode(m[k]), jsonEncode(n[k]), reason: '${n['id']} $k');
        }
      }
    });

    test('the right answer is not always the first option', () {
      final files = [
        ...drafts,
        ...Directory('assets/content/lessons')
            .listSync()
            .whereType<File>()
            .where((f) =>
                f.uri.pathSegments.last.startsWith('fq_n_') &&
                f.path.endsWith('.json')),
      ];
      final at = <int, int>{};
      for (final f in files.where((f) => f.path.contains('fq_n_'))) {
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
  });

  group('fiqh entry in the prayer section', () {
    Lesson lessonFor(String section, AgeBand band, String id) =>
        Lesson.fromJson({
          'id': id,
          'title': 'درس $id',
          'icon': '🕌',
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

    Future<void> showPrayer(WidgetTester t, int age,
        {required int fiqh}) async {
      final band = bandForAge(age);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) =>
                const SectionScreen(sectionId: SectionIds.prayer)),
        GoRoute(
            path: '/section/:id',
            builder: (_, s) =>
                Scaffold(body: Text('section ${s.pathParameters['id']}'))),
      ]);
      await t.pumpWidget(ProviderScope(
        key: ValueKey('$age-$fiqh'),
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(age)),
          sectionLessonsProvider((section: SectionIds.prayer, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.prayer, band, 'p_$age')]),
          sectionLessonsProvider((section: SectionIds.fiqh, band: band))
              .overrideWith((_) async => [
                    for (var i = 1; i <= fiqh; i++)
                      lessonFor(SectionIds.fiqh, band, 'fq_$i'),
                  ]),
          // «أحكام التجويد» قسم «قرآني» وحده: لا يظهر في «صلاتي».
          sectionLessonsProvider((section: SectionIds.tajweed, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.tajweed, band, 'tj_1')]),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    test('a sub-section of «صلاتي», never a tile on the homes', () {
      final s = findSection(SectionIds.fiqh)!;
      expect(s.title, 'فقه عباداتي');
      expect(s.parent, SectionIds.prayer);
      expect(appSections.map((s) => s.id), isNot(contains(SectionIds.fiqh)));
      expect(SectionIds.all, isNot(contains(SectionIds.fiqh)));
      expect(
          subSectionsOf(SectionIds.prayer).map((s) => s.id), [SectionIds.fiqh]);
      expect(subSectionsOf(SectionIds.quran).map((s) => s.id),
          [SectionIds.tajweed]);
      expect(subSectionsOf(SectionIds.arabic), isEmpty);
    });

    testWidgets('ages 8 to 14 see it once its lessons are in the app',
        (t) async {
      for (final age in [7, 10, 13]) {
        await showPrayer(t, age, fiqh: 10);
        final tile = find.byKey(const Key('open_fiqh'));
        expect(find.byKey(const Key('open_tajweed')), findsNothing);
        if (bandForAge(age) == AgeBand.atfal) {
          expect(tile, findsNothing, reason: 'age $age');
          continue;
        }
        expect(tile, findsOneWidget, reason: 'age $age');
        expect(find.text('فقه عباداتي'), findsOneWidget);
        expect(find.text('10 دروس'), findsOneWidget);
        expect(find.text('درس p_$age'), findsOneWidget);
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(find.text('section fiqh'), findsOneWidget);
      }
    });

    testWidgets('no approved lessons yet, no tile', (t) async {
      await showPrayer(t, 10, fiqh: 0);
      expect(find.byKey(const Key('open_fiqh')), findsNothing);
      expect(find.text('درس p_10'), findsOneWidget);
    });

    testWidgets('its own screen: its title on top and its lessons', (t) async {
      final band = bandForAge(12);
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => kid(12)),
          sectionLessonsProvider((section: SectionIds.fiqh, band: band))
              .overrideWith(
                  (_) async => [lessonFor(SectionIds.fiqh, band, 'fq_1')]),
        ],
        child:
            const MaterialApp(home: SectionScreen(sectionId: SectionIds.fiqh)),
      ));
      await t.pumpAndSettle();
      expect(find.text('فقه عباداتي'), findsOneWidget);
      expect(find.text('درس fq_1'), findsOneWidget);
      expect(find.text('قريبًا إن شاء الله'), findsNothing);
    });
  });
}
