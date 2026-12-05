import 'dart:io';

import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/domain/age_band.dart';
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
  test('every story file is valid, sourced and still a draft', () {
    final stories = _assetStories();
    expect(stories.length, 4);
    for (final s in stories) {
      expect(s.sourceType, 'quran');
      expect(s.contentVerified, isFalse,
          reason: '${s.id}: لا تُعتمد قصة إلا بموافقة المراجع');
      for (final sc in s.scenes) {
        final a = sc.ayah;
        if (a == null) continue;
        expect(a.to, lessThanOrEqualTo(_ayahCounts[a.surah]!),
            reason: '${s.id}: ${a.surah}:${a.to}');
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

  testWidgets('children see no stories while all are drafts', (t) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final kids = c.listen(storiesProvider(AgeBand.atfal), (_, __) {});
    final all = c.listen(allStoriesProvider, (_, __) {});
    await t.runAsync(() async {
      await c.read(storiesProvider(AgeBand.atfal).future);
      await c.read(allStoriesProvider.future);
    });
    expect(kids.read().value, isEmpty);
    expect(all.read().value!.length, 4);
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
    expect(find.byKey(const Key('story_draft_banner')), findsOneWidget);
    expect(find.textContaining('آية ١٣٩'), findsNothing); // النص بأرقام المصدر
    expect(find.textContaining('آية 139'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_lesson')), findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('story_counter'))).data, '٨ من ٨');
  });
}
