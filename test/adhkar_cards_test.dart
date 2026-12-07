import 'package:buraq/domain/adhkar_card.dart';
import 'package:buraq/domain/hadith.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/adhkar/adhkar_cards_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
