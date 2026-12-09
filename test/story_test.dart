import 'dart:io';

import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// عدد آيات السور المستخدمة في القصص، للتحقق من المراجع.
const _ayahCounts = {11: 123, 21: 112, 28: 88, 37: 182};

List<Story> _assetStories() => [
      for (final f
          in Directory('assets/content/stories').listSync()
            ..sort((a, b) => a.path.compareTo(b.path)))
        if (f.path.endsWith('.json'))
          Story.fromJsonString(File(f.path).readAsStringSync()),
    ];

Map<String, dynamic> _json({bool verified = false, List<dynamic>? scenes}) => {
      'id': 'x',
      'title': 'قصة',
      'bands': ['atfal'],
      'source_type': 'quran',
      'source_note': 'القرآن الكريم',
      'content_verified': verified,
      'scenes': scenes ??
          [
            {
              'emoji': '🌅',
              'narration': 'أ',
              'ayah': {'surah': 1, 'from': 1}
            },
            {'emoji': '⛵', 'narration': 'ب'},
            {'emoji': '🐋', 'narration': 'ج'},
          ],
    };

/// تحميل الأصول حقيقي؛ ننتظر بإطارات ثابتة بدل pumpAndSettle.
Future<void> _settle(WidgetTester t) async {
  await t
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  for (var i = 0; i < 25; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('prophet stories are valid, sourced and approved by the reviewer', () {
    final stories = [
      for (final s in _assetStories())
        if (s.sourceType == 'quran') s,
    ];
    expect(stories.map((s) => s.id),
        ['s_ibrahim', 's_musa_baby', 's_nuh', 's_yunus']);
    for (final s in stories) {
      // وافق عليها المراجع الشرعي (ورقة المراجعة 8، 9 ديسمبر 2026).
      expect(s.contentVerified, isTrue, reason: s.id);
      expect(s.sourceNote, contains('ورقة المراجعة 8'), reason: s.id);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia}, reason: s.id);
      for (final sc in s.scenes) {
        // قرار المراجع: السرد كلام غير مباشر، فلا يُقرأ كأنه لفظ الآية اللي تحته.
        expect(sc.narration ?? '', isNot(contains(':')), reason: s.id);
        final a = sc.ayah;
        if (a == null) continue;
        expect(a.to, lessThanOrEqualTo(_ayahCounts[a.surah]!),
            reason: '${s.id}: ${a.surah}:${a.to}');
      }
    }
  });

  test('illustrated tales: drawn scenes, no people, no religious text', () {
    final tales = [
      for (final s in _assetStories())
        if (s.sourceType != 'quran') s,
    ];
    expect(tales.map((s) => s.id),
        ['s_dove_ant', 's_elephant_spring', 's_tortoise_rabbit']);
    // نص لا يحتاج المراجع الشرعي: بلا آيات ولا أحاديث ولا كلام ديني.
    const religious = [
      'الله',
      'النبي',
      'رسول',
      'ﷺ',
      'القرآن',
      'حديث',
      'سورة',
      'آية',
      'عليه السلام',
      'رضي',
    ];
    for (final s in tales) {
      expect(s.sourceType, 'educational');
      expect(s.contentVerified, isTrue);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia});
      expect(s.scenes, hasLength(4));
      final words = [
        s.title,
        s.lesson!,
        for (final sc in s.scenes) sc.narration!,
      ].join(' ');
      for (final w in religious) {
        expect(words, isNot(contains(w)), reason: '${s.id}: $w');
      }
      for (final sc in s.scenes) {
        expect(sc.ayah, isNull);
        expect(File(sc.image!).existsSync(), isTrue, reason: sc.image);
      }
    }
  });

  test('drafts never reach children; verified stories reach their bands', () {
    final draft = Story.fromJson(_json());
    final ok = Story.fromJson(_json(verified: true));
    expect(draft.visibleFor(AgeBand.atfal), isFalse);
    expect(ok.visibleFor(AgeBand.atfal), isTrue);
    expect(ok.visibleFor(AgeBand.murahiqun), isFalse);
  });

  test('a story needs scenes, a source, and verses when it is from the Quran',
      () {
    expect(
        () => Story.fromJson(_json(scenes: [
              {'emoji': '🌅', 'narration': 'أ'},
            ])),
        throwsFormatException);
    expect(
        () => Story.fromJson(_json(scenes: [
              for (var i = 0; i < 3; i++) {'emoji': '🌅', 'narration': 'أ'},
            ])),
        throwsFormatException);
    expect(() => AyahRef.fromJson({'surah': 115, 'from': 1}),
        throwsFormatException);
  });

  testWidgets('children see every approved story for their band', (t) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final kids = c.listen(storiesProvider(AgeBand.atfal), (_, __) {});
    final teens = c.listen(storiesProvider(AgeBand.murahiqun), (_, __) {});
    final all = c.listen(allStoriesProvider, (_, __) {});
    await t.runAsync(() async {
      await c.read(storiesProvider(AgeBand.atfal).future);
      await c.read(storiesProvider(AgeBand.murahiqun).future);
      await c.read(allStoriesProvider.future);
    });
    expect(kids.read().value!.map((s) => s.id), [
      's_dove_ant',
      's_elephant_spring',
      's_ibrahim',
      's_musa_baby',
      's_nuh',
      's_tortoise_rabbit',
      's_yunus',
    ]);
    expect(teens.read().value, isEmpty);
    expect(all.read().value!.length, 7);
  });

  testWidgets('a drawn tale shows its pictures and ends with its lesson',
      (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        storyProvider.overrideWith(
            (_, id) async => _assetStories().firstWhere((s) => s.id == id)),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoryScreen(storyId: 's_dove_ant')),
      ),
    ));
    await _settle(t);
    expect(find.byKey(const Key('story_draft_banner')), findsNothing);
    final img = t.widget<Image>(find.byKey(const Key('story_image_0')));
    expect((img.image as AssetImage).assetName,
        'assets/brand/stories/s_dove_ant_1.webp');
    expect(find.textContaining('نملة صغيرة'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_lesson')), findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('story_counter'))).data, '5 من 5');
  });

  testWidgets('the shelf and the list show the drawn covers', (t) async {
    final kid = Child(
        id: 1,
        nickname: 'سلمى',
        avatar: 'star',
        birthYear: DateTime.now().year - 7,
        birthMonth: 1);
    // القصص من الملفات مباشرة: صور الاختبار اللي قبله بتشغل قراءة الأصول.
    final overrides = [
      selectedChildProvider.overrideWith((_) async => kid),
      storiesProvider.overrideWith((_, band) async => [
            for (final s in _assetStories())
              if (s.visibleFor(band)) s,
          ]),
    ];
    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Column(children: [StoriesShelf()]))),
      ),
    ));
    await _settle(t);
    expect(find.text('قصص مصوّرة (7)'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('stories_fan')),
            matching: find.byType(Image)),
        findsNWidgets(3));

    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: StoriesScreen()),
      ),
    ));
    await _settle(t);
    expect(find.text('قصص مصوّرة'), findsOneWidget);
    // القائمة بقت أطول من الشاشة (القصص المرسومة وقصص الأنبياء): ننزل لكل قصة.
    // القصص المرسومة غلافها أول مشهد، وقصص الأنبياء بلا رسوم فغلافها أيقونة.
    const drawn = {'s_dove_ant', 's_elephant_spring', 's_tortoise_rabbit'};
    for (final id in [
      's_dove_ant',
      's_elephant_spring',
      's_ibrahim',
      's_musa_baby',
      's_nuh',
      's_tortoise_rabbit',
      's_yunus',
    ]) {
      final tile = find.byKey(Key('story_$id'));
      await t.scrollUntilVisible(tile, 120);
      expect(tile, findsOneWidget);
      expect(find.byKey(Key('story_cover_$id')),
          drawn.contains(id) ? findsOneWidget : findsNothing);
      // كلها معتمدة: مفيش شارة «مسودة» على أي قصة في قائمة الأطفال.
      expect(find.descendant(of: tile, matching: find.text('مسودة')),
          findsNothing);
    }
  });

  testWidgets('the reader turns pages and ends with the lesson', (t) async {
    final fake = Surah(number: 37, name: 'الصافات', ayahs: [
      for (var i = 1; i <= 182; i++)
        Ayah(number: i, numberInSurah: i, text: 'آية $i', audioUrl: ''),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        surahProvider.overrideWith((_, __) async => fake),
        storyProvider.overrideWith(
            (_, id) async => _assetStories().firstWhere((s) => s.id == id)),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoryScreen(storyId: 's_yunus')),
      ),
    ));
    await _settle(t);
    expect(find.byKey(const Key('story_draft_banner')), findsNothing);
    expect(find.textContaining('آية 139'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_lesson')), findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('story_counter'))).data, '8 من 8');
  });
}
