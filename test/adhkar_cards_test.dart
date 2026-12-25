import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/core/widgets/more_below.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/adhkar_card.dart';
import 'package:buraq/domain/hadith.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/adhkar/adhkar_cards_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/large_text.dart';
import 'helpers/narrow_phone.dart';

Lesson _lesson(String id, String hadith, {bool verified = true}) =>
    Lesson.fromJson({
      'id': id,
      'title': 'عنوان $id',
      'section': 'adhkar',
      'band': 'atfal',
      'source_type': 'sahih_sunnah',
      'content_verified': verified,
      'steps': [
        {'type': 'hadith', 'hadith': hadith},
        {'type': 'reward', 'stars': 3},
      ],
    });

Hadith _h(String id, String matn) => Hadith(
    id: id,
    collection: 'صحيح البخاري',
    number: 1,
    narrator: 'راوٍ',
    matn: matn,
    url: 'https://sunnah.com/bukhari:1');

void main() {
  setUpAll(loadAppFont);

  test('only the quoted words are taken, verbatim', () {
    expect(AdhkarCard.quotedPhrases('قال: «أ ب» ثم قال «ج»'), ['أ ب', 'ج']);
    expect(AdhkarCard.quotedPhrases('بلا اقتباس'), isEmpty);
  });

  test('cards come from verified lessons only, without repeats', () {
    final cards = AdhkarCard.build(
      [
        _lesson('a', 'h1'),
        _lesson('b', 'h1'),
        _lesson('c', 'h2', verified: false),
        _lesson('d', 'h3'),
      ],
      {
        'h1': _h('h1', 'قال «ذكر»'),
        'h2': _h('h2', 'قال «غير معتمد»'),
        'h3': _h('h3', 'بلا اقتباس'),
      },
      audioAssets: {AdhkarCard.audioPathFor('h1')},
    );
    expect(cards.map((c) => c.lessonId), ['a']);
    expect(cards.single.phrases, ['ذكر']);
    expect(cards.single.audio, 'assets/audio/adhkar/h1.mp3');
  });

  /// بطاقات التطبيق نفسها، من ملفات الدروس والأحاديث مباشرة.
  List<AdhkarCard> realCards() {
    String read(String path) => File(path).readAsStringSync();
    final lessons = [
      for (final f in Directory('assets/content/lessons').listSync())
        if (f is File && f.path.endsWith('.json'))
          Lesson.fromJsonString(f.readAsStringSync()),
    ].where((l) => l.section == 'adhkar').toList();
    return AdhkarCard.build(lessons, {
      for (final l in lessons)
        for (final s in l.steps)
          if (s.hadith case final id?)
            id: Hadith.fromJsonString(read('assets/content/hadith/$id.json')),
    });
  }

  /// البطاقة [c] وحدها، وخط الهاتف [text] من المعتاد.
  Future<void> show(WidgetTester t, AdhkarCard c, {double text = 1}) async {
    await t.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        selectedChildProvider.overrideWith((_) async => null),
        adhkarCardsProvider.overrideWith((_, __) async => [c]),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, page) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: AppTextScaler(TextScaler.linear(text))),
          child: page!,
        ),
        home: const Directionality(
            textDirection: TextDirection.rtl, child: AdhkarCardsScreen()),
      ),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('in the largest text no word is broken, on the narrowest phone',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = narrowPhone;
    addTearDown(t.view.reset);
    for (final c in realCards()) {
      await show(t, c, text: 2);
      expect(spoiledText(t), isEmpty, reason: c.title);
    }
  });

  for (final (name, size) in [
    ('the smallest phone', const Size(360, 592)),
    ('a usual phone', const Size(393, 780)),
    ('a tablet', const Size(600, 960)),
  ]) {
    testWidgets('on $name each dhikr is as big as its card allows', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final cards = realCards();
      expect(cards.length, greaterThan(4));
      for (final c in cards) {
        await show(t, c);
        final page = t
            .state<ScrollableState>(find
                .descendant(
                    of: find.byType(MoreBelow),
                    matching: find.byType(Scrollable))
                .first)
            .position;
        final font = t.widget<Text>(find.text('«${c.phrases.first}»')).style!;
        final more = find.byKey(const Key('more_below'));
        if (page.maxScrollExtent == 0) {
          expect(more, findsNothing, reason: c.title);
        } else {
          // لا يُمرَّر إلا ما لم يتسع له المكان بأصغر خط، وعليه سهم.
          expect(font.fontSize, 23, reason: c.title);
          expect(more, findsOneWidget, reason: c.title);
          for (var i = 0; i < 9 && more.evaluate().isNotEmpty; i++) {
            await t.tap(more);
            await t.pumpAndSettle();
          }
        }
        final ref = t.getRect(find.byKey(const Key('adhkar_ref_0')));
        expect(ref.bottom,
            lessThan(t.getRect(find.byKey(const Key('adhkar_card_0'))).bottom),
            reason: c.title);
      }
    });
  }

  testWidgets('the screen shows the approved adhkar and swipes between them',
      (t) async {
    await t.pumpWidget(const ProviderScope(
      child: MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: AdhkarCardsScreen()),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('adhkar_card_0')), findsOneWidget);
    expect(find.textContaining('صحيح البخاري'), findsWidgets);
    expect(find.byKey(const Key('adhkar_play_0')), findsNothing);
    final counter = t.widget<Text>(find.byKey(const Key('adhkar_counter')));
    expect(counter.data, startsWith('1 من '));
    await t.drag(find.byKey(const Key('adhkar_pages')), const Offset(500, 0));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('adhkar_counter'))).data,
        startsWith('2 من '));
  });
}
