import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show BoxHeightStyle;

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/core/widgets/more_below.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/domain/hadith.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:buraq/features/lesson/meanings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/emoji_finder.dart';
import 'helpers/ink.dart';
import 'helpers/large_text.dart';

/// خطوات الدروس على الموبايل الصغير، بخط التطبيق نفسه ومن ملفات الدروس نفسها:
/// الاختيارات كلها ظاهرة بلا تمرير، والألعاب على قدّ الشاشة، والأزرار لا
/// تختفي، وما لا يتسع له المكان عليه سهم يقول إن تحته باقيًا.

/// ما يبقى للتطبيق من الشاشة بعد شريطي النظام: أصغر موبايل، والموبايل العادي.
const _small = Size(360, 592);
const _phone = Size(360, 728);

typedef _Json = Map<String, dynamic>;
typedef _Case = ({_Json lesson, _Json step});

final List<_Json> _lessons = [
  for (final f in Directory('assets/content/lessons').listSync())
    if (f is File && f.path.endsWith('.json'))
      jsonDecode(f.readAsStringSync()) as _Json,
];

List<_Case> _all(String type) => [
      for (final l in _lessons)
        for (final s in (l['steps'] as List).cast<_Json>())
          if (s['type'] == type) (lesson: l, step: s),
    ];

/// أطول [n] خطوات من كل شكل: إن اتسعت الشاشة لها اتسعت لأخواتها الأقصر.
List<_Case> _longest(
  Iterable<_Case> all, {
  required String Function(_Case) shape,
  required int Function(_Case) length,
  int n = 2,
}) {
  final groups = <String, List<_Case>>{};
  for (final c in all) {
    (groups[shape(c)] ??= []).add(c);
  }
  return [
    for (final g in groups.values)
      ...(g..sort((a, b) => length(b).compareTo(length(a)))).take(n),
  ];
}

int _chars(Iterable<Object?> texts) =>
    texts.fold(0, (n, s) => n + (s as String? ?? '').runes.length);

List<String> _options(_Case c) => (c.step['options'] as List).cast<String>();

/// أسئلة الاختيار بلا آية فوقها (نص الآية يصل من الإنترنت، وله سهمه).
final List<_Case> _questions = _longest(
  _all('choose').where((c) => c.step['ayah'] == null),
  shape: (c) => [
    c.lesson['band'] == 'buraem',
    _options(c).length,
    _options(c).any((o) => o.runes.length > 8),
    c.step['prompt'] != null,
    c.step['audio'] != null,
    c.step['tip'] != null,
  ].join(' '),
  length: (c) => _chars([c.step['question'], ..._options(c)]),
);

/// الفاتحة والإخلاص من ملفات المصدر المحفوظة للاختبار (لا نص يُكتب يدويًا).
class _Source implements QuranSource {
  static List<_Json> _file(int n) => ((jsonDecode(
              File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
          as _Json)['data'] as List)
      .cast<_Json>();

  @override
  Future<Surah> surah(int n) async =>
      parseSurah(n, _file(n), fatiha: n == 1 ? null : _file(1));
}

/// سورة من جمل عادية، آخر كلمة في كل منها طويلة ورقم آخرها من ثلاثة أرقام.
class _LongWords implements QuranSource {
  _LongWords([this.end = last]);

  /// آخر كلمة في كل آية.
  final String end;
  static const last = 'والمستمعونهما';

  @override
  Future<Surah> surah(int n) async => Surah(
      number: n,
      name: 'سورة للتجربة',
      ayahs: List.generate(
          108,
          (i) => Ayah(
              number: i + 1,
              numberInSurah: i + 1,
              text: 'جملة عادية $end',
              audioUrl: '$i')));
}

/// قارئ وهمي: كل آية تنتظر أن ينهيها الاختبار.
class _Reciter implements QuranPlayer {
  final started = <List<String>>[];
  int stops = 0, _run = 0;
  Completer<void>? _ayah;

  void finishAyah() => _ayah!.complete();

  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    final run = ++_run;
    started.add(urls);
    for (var i = 0; i < urls.length; i++) {
      for (var r = 0; r < repeatEach; r++) {
        if (run != _run) return;
        onAyah?.call(i);
        await (_ayah = Completer<void>()).future;
      }
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    stops++;
    if (_ayah case final a? when !a.isCompleted) a.complete();
  }
}

/// راوٍ وهمي: المقطع يستمر حتى يُوقَف.
class _Narrator implements LessonAudio {
  final played = <String>[];
  Completer<void>? _clip;

  @override
  Future<void> play(Lesson lesson) async {}

  @override
  Future<void> playAsset(String path) {
    played.add(path);
    return (_clip = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    if (_clip case final c? when !c.isCompleted) c.complete();
  }
}

Future<void> _open(WidgetTester t, _Case c, Size size,
    {QuranPlayer? reciter,
    LessonAudio? narrator,
    QuranSource? quran,
    double font = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  final lesson = Lesson.fromJson({
    ...c.lesson,
    'steps': [
      c.step,
      {'type': 'reward', 'stars': 3},
    ],
  });
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      lessonProvider('fit').overrideWith((_) async => lesson),
      quranSourceProvider.overrideWithValue(quran ?? _Source()),
      quranPlayerProvider.overrideWithValue(reciter ?? _Reciter()),
      if (narrator != null) lessonAudioProvider.overrideWithValue(narrator),
      hadithProvider.overrideWith((_, id) async => Hadith.fromJsonString(
          File('assets/content/hadith/$id.json').readAsStringSync())),
      meaningsProvider.overrideWith((_, __) async => null),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      // [font]: تكبير الخط من إعدادات الجهاز.
      builder: (c, page) => MediaQuery(
        data: MediaQuery.of(c).copyWith(
            textScaler: AppTextScaler(TextScaler.linear(font), larger: false)),
        child: Directionality(textDirection: TextDirection.rtl, child: page!),
      ),
      home: const LessonScreen(lessonId: 'fit'),
    ),
  ));
  await t.pumpAndSettle();
}

_Json _lesson(String band, {String title = 'درس'}) => {
      'id': 'fit',
      'title': title,
      'band': band,
      'source_type': 'quran',
    };

final _more = find.byKey(const Key('more_below'));
final _scroll = find
    .descendant(of: find.byType(MoreBelow), matching: find.byType(Scrollable))
    .first;

ScrollPosition _position(WidgetTester t) =>
    t.state<ScrollableState>(_scroll).position;

/// العنصر كله ظاهر على الصفحة الآن، من غير أن يمرّرها أحد.
bool _inView(WidgetTester t, String key) {
  final page = t.getRect(_scroll);
  final box = t.getRect(find.byKey(Key(key)));
  return box.top >= page.top - 1 &&
      box.bottom <= page.bottom + 1 &&
      box.left >= page.left - 1 &&
      box.right <= page.right + 1;
}

/// حجم [text] كما يظهر على الشاشة: خطه بعد أي تصغير حوله.
double _drawnSize(WidgetTester t, Finder where, String text) {
  final p = t.renderObject<RenderParagraph>(find.descendant(
      of: find.descendant(of: where, matching: find.text(text)),
      matching: find.byType(RichText)));
  return p.textScaler.scale(p.text.style!.fontSize!) *
      p.getTransformTo(null).getMaxScaleOnAxis();
}

/// كلام قُطع بـ«…» على الشاشة.
List<String> _cut(WidgetTester t) => [
      for (final p in t.allRenderObjects.whereType<RenderParagraph>())
        if (p.didExceedMaxLines) p.text.toPlainText(),
    ];

void main() {
  setUpAll(loadAppFont);

  group('questions', () {
    test('every shape of question is covered', () {
      expect(_questions.length, greaterThan(20));
      expect(_questions.where((c) => c.lesson['band'] == 'buraem'), isNotEmpty);
      expect(_questions.map((c) => _options(c).length).toSet(),
          containsAll(<int>{2, 3}));
    });

    for (final (name, size) in [('smallest', _small), ('usual', _phone)]) {
      testWidgets('every choice shows without scrolling on the $name phone',
          (t) async {
        for (final c in _questions) {
          await _open(t, c, size);
          final why = '${c.lesson['id']}: ${c.step['question']}';
          for (var i = 0; i < _options(c).length; i++) {
            expect(_inView(t, 'option_$i'), isTrue, reason: '$why ← $i');
            expect(t.getSize(find.byKey(Key('option_$i'))).height,
                greaterThanOrEqualTo(56),
                reason: why);
          }
          expect(_more, findsNothing, reason: why);
          expect(_cut(t), isEmpty, reason: why);
        }
      });
    }

    testWidgets('the words of one question are all one size', (t) async {
      bool word(String o) => emojiAsset(o) == null;
      int width(_Case c, int Function(int, int) pick) => [
            for (final o in _options(c))
              if (word(o)) o.length
          ].reduce(pick);
      final all = _longest(
        _all('choose').where((c) =>
            c.step['ayah'] == null &&
            c.lesson['band'] != 'buraem' &&
            _options(c).every((o) => o.runes.length <= 8) &&
            _options(c).where(word).length > 1),
        // حرفان بجانب كلمة، وكلمة قصيرة بجانب أعرض منها.
        shape: (c) => '${width(c, min) <= 2} ${width(c, max) <= 2} '
            '${_options(c).length} ${c.step['prompt'] != null}',
        length: (c) => width(c, max) - width(c, min),
        n: 4,
      );
      expect(all, hasLength(greaterThan(12)));
      for (final (size, font) in [
        (_small, 1.0),
        (_phone, 1.0),
        (_phone, 1.3)
      ]) {
        for (final c in all) {
          await _open(t, c, size, font: font);
          final drawn = {
            for (final (i, o) in _options(c).indexed)
              if (word(o)) o: _drawnSize(t, find.byKey(Key('option_$i')), o)
          };
          final sizes = drawn.values;
          expect(sizes.reduce(max) - sizes.reduce(min), lessThan(0.5),
              reason: '${c.lesson['id']} $size ×$font: $drawn');
          expect(sizes.first, greaterThan(15), reason: '$drawn');
        }
      }
    });

    testWidgets('an answer never pushes the choices out of sight', (t) async {
      for (final c in _questions) {
        await _open(t, c, _small);
        final why = '${c.lesson['id']}: ${c.step['question']}';
        final answer = c.step['answer'] as int;
        final n = _options(c).length;
        // خطأ: لوحة التشجيع تأخذ من أسفل الشاشة، والباقي يظل ظاهرًا فوقها.
        final wrong = answer == n - 1 ? 0 : n - 1;
        await t.tap(find.byKey(Key('option_$wrong')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('try_again')), findsOneWidget, reason: why);
        for (var i = 0; i < n; i++) {
          if (i != wrong) {
            expect(_inView(t, 'option_$i'), isTrue, reason: '$why ← $i');
          }
        }
        // صواب: الاختيار الصحيح بعلامته ظاهر، ومعه «التالي» والقاعدة.
        await t.tap(find.byKey(Key('option_$answer')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('well_done')), findsOneWidget, reason: why);
        expect(_inView(t, 'option_$answer'), isTrue, reason: why);
        expect(
            find.byKey(const Key('next_button')).hitTestable(), findsOneWidget,
            reason: why);
        // انتهى السؤال: لا سهم يدعوه للنزول.
        expect(_more, findsNothing, reason: why);
      }
    });

    /// يخطئ مرة، فتطلع لوحة «حاول مرة أخرى».
    Future<void> miss(WidgetTester t, _Case c) async {
      final n = _options(c).length;
      await t.tap(
          find.byKey(Key('option_${c.step['answer'] == n - 1 ? 0 : n - 1}')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('try_again')), findsOneWidget);
    }

    testWidgets('on the usual phone a miss moves nothing', (t) async {
      for (final c in _questions) {
        await _open(t, c, _phone);
        final why = '${c.lesson['id']}: ${c.step['question']}';
        final before = t.getRect(find.byKey(const Key('option_0')));
        await miss(t, c);
        expect(_position(t).pixels, 0, reason: why);
        expect(t.getRect(find.byKey(const Key('option_0'))), before,
            reason: why);
        if (c.step['prompt'] != null) {
          expect(_inView(t, 'choose_prompt'), isTrue, reason: why);
        }
      }
    });

    testWidgets('the letter in question stays whole after a miss, dots and all',
        (t) async {
      // والحرف المكتوب في السؤال نفسه ظاهر في فقاعته على كل حال.
      final letters = [
        for (final c in _all('choose'))
          if (c.step['prompt'] case final String p
              when RegExp('[ء-ي]').hasMatch(p) &&
                  !(c.step['question'] as String).contains(p))
            c,
      ];
      expect(letters.length, greaterThan(10));
      for (final c in letters) {
        await _open(t, c, _small);
        await miss(t, c);
        expect(_inView(t, 'choose_prompt'), isTrue,
            reason: '${c.lesson['id']}: ${c.step['prompt']}');
      }
    });

    testWidgets(
        'with the device font enlarged, nothing spills or hides quietly',
        (t) async {
      for (final font in [1.3, 2.0]) {
        for (final c in _questions) {
          await _open(t, c, _small, font: font);
          final why = '×$font ${c.lesson['id']}: ${c.step['question']}';
          expect(t.takeException(), isNull, reason: why);
          expect(spoiledText(t), isEmpty, reason: why);
          final all = [
            for (var i = 0; i < _options(c).length; i++)
              _inView(t, 'option_$i'),
          ];
          // الخط المكبّر قليلًا يتسع له المكان، وما فوقه عليه سهم.
          if (all.contains(false)) {
            expect(font, 2.0, reason: why);
            expect(_more, findsOneWidget, reason: why);
          }
        }
      }
    });

    testWidgets('the praise never touches the button beside it', (t) async {
      final c = _questions.firstWhere((c) =>
          c.lesson['band'] != 'buraem' &&
          _options(c).every((o) => o.runes.length <= 8));
      for (final (size, font) in [(const Size(320, 480), 2.0), (_phone, 1.0)]) {
        await _open(t, c, size, font: font);
        final answer = find.byKey(Key('option_${c.step['answer']}'));
        await t.ensureVisible(answer);
        await t.tap(answer);
        await t.pumpAndSettle();
        final praise = t.getRect(find.descendant(
            of: find.byKey(const Key('well_done')),
            matching: find.text('أحسنت!')));
        final button = t.getRect(find.byKey(const Key('next_button')));
        expect(praise.left - button.right, greaterThanOrEqualTo(8),
            reason: '$size ×$font');
      }
    });

    testWidgets('words too wide for their tiles get wide rows', (t) async {
      final all = _longest(
        _all('choose').where((c) =>
            c.step['ayah'] == null &&
            c.lesson['band'] != 'buraem' &&
            _options(c).every((o) => o.runes.length <= 8) &&
            _options(c).any((o) => o.length > 5 && emojiAsset(o) == null)),
        shape: (c) => '${_options(c).length} ${c.step['prompt'] != null}',
        length: (c) => _options(c).map((o) => o.length).reduce(max),
        n: 12,
      );
      expect(all, hasLength(greaterThan(20)));
      for (final (font, least) in [(1.0, 16), (2.0, 24)]) {
        for (final c in all) {
          await _open(t, c, _small, font: font);
          for (final (i, o) in _options(c).indexed) {
            final why = '×$font ${c.lesson['id']}: $o';
            expect(_drawnSize(t, find.byKey(Key('option_$i')), o),
                greaterThan(least),
                reason: why);
            expect(_inView(t, 'option_$i'), isTrue, reason: why);
          }
          expect(spoiledText(t), isEmpty, reason: '${c.lesson['id']}');
        }
      }
    });

    testWidgets('a word with a letter missing stays on one line', (t) async {
      final all = _all('choose')
          .where((c) => '${c.step['question']}'.contains('…ـ'))
          .toList();
      expect(all, isNotEmpty);
      for (final c in all) {
        for (final (size, font) in const [
          (Size(320, 520), 1.0),
          (Size(320, 520), 2.0),
          (_small, 1.0),
        ]) {
          await _open(t, c, size, font: font);
          expect(spoiledText(t), isEmpty,
              reason: '${c.lesson['id']} $size ×$font');
        }
      }
    });

    testWidgets('names under pictures and numbers stay whole in big text',
        (t) async {
      final all = [
        for (final c in _all('choose'))
          if (c.lesson['band'] != 'buraem' &&
              (c.step['option_labels'] != null ||
                  _options(c).every((o) => RegExp(r'^\d+$').hasMatch(o))))
            c,
      ];
      expect(all, hasLength(greaterThan(25)));
      for (final size in [_small, _phone]) {
        for (final c in all) {
          await _open(t, c, size, font: 2);
          expect(spoiledText(t), isEmpty,
              reason: '$size ${c.lesson['id']}: ${c.step['question']}');
        }
      }
    });

    testWidgets('a roomy screen keeps the big picture and tiles', (t) async {
      final c = _all('choose').firstWhere((c) =>
          c.step['prompt'] != null &&
          c.step['ayah'] == null &&
          _options(c).every((o) => o.runes.length <= 8));
      await _open(t, c, const Size(600, 960));
      expect(t.getSize(find.byKey(const Key('option_0'))).height,
          greaterThanOrEqualTo(136));
    });

    // من لا يقرأ يختار بعينه: «الركوع» أم «السجود»؟
    testWidgets('a picture to choose fills its tile', (t) async {
      final all = _longest(
        _all('choose').where((c) =>
            c.step['ayah'] == null &&
            c.step['option_labels'] == null &&
            _options(c).every((o) => emojiAsset(o) != null)),
        shape: (c) => '${c.lesson['band']} ${_options(c).length} '
            '${c.step['audio'] != null}',
        length: (c) => (c.step['question'] as String).length,
      );
      expect(all.map((c) => _options(c).length).toSet(), {2, 3});
      for (final size in [const Size(320, 520), _small, _phone]) {
        for (final c in all) {
          await _open(t, c, size);
          for (var i = 0; i < _options(c).length; i++) {
            final tile = find.byKey(Key('option_$i'));
            final picture = t.getSize(
                find.descendant(of: tile, matching: find.byType(Image)));
            final why = '$size ${c.lesson['id']} ← $i';
            expect(
                picture.width / t.getSize(tile).shortestSide, greaterThan(0.7),
                reason: why);
            expect(_inView(t, 'option_$i'), isTrue, reason: why);
          }
        }
      }
    });
  });

  group('games', () {
    testWidgets('matching: both columns show whole', (t) async {
      final all = _longest(_all('match'),
          shape: (c) => '${(c.step['pairs'] as List).length}',
          length: (c) =>
              _chars((c.step['pairs'] as List).expand((p) => p as List)),
          n: 4);
      expect(all, isNotEmpty);
      for (final c in all) {
        await _open(t, c, _small);
        for (var i = 0; i < (c.step['pairs'] as List).length; i++) {
          for (final side in ['a', 'b']) {
            expect(_inView(t, 'match_${side}_$i'), isTrue,
                reason: '${c.lesson['id']} $side$i');
          }
        }
        expect(_cut(t), isEmpty, reason: '${c.lesson['id']}');
      }
    });

    testWidgets('ordering: the next piece is always in sight, start to end',
        (t) async {
      final all = _longest(_all('order').where((c) => c.step['items'] != null),
          shape: (c) =>
              '${c.step['pictures'] != null} ${c.step['prompt'] != null} '
              '${(c.step['items'] as List).length}',
          length: (c) => _chars(c.step['items'] as List));
      expect(all.length, greaterThan(6));
      expect(all.where((c) => c.step['prompt'] != null), isNotEmpty);
      for (final c in all) {
        await _open(t, c, _small);
        final n = (c.step['items'] as List).length;
        // «رتّب الحروف لتكتب اسم الصورة»: الصورة كبيرة فوق حروفها.
        if (c.step['prompt'] case final String picture) {
          expect(t.getSize(findEmoji(picture)).height, greaterThan(60),
              reason: '${c.lesson['id']}');
          expect(_inView(t, 'game_picture'), isTrue,
              reason: '${c.lesson['id']}');
        }
        for (var i = 0; i < n; i++) {
          final why = '${c.lesson['id']} ← $i';
          expect(_inView(t, 'order_item_$i'), isTrue, reason: why);
          await t.tap(find.byKey(Key('order_item_$i')));
          await t.pumpAndSettle();
        }
        expect(find.byKey(const Key('game_done')), findsOneWidget);
        expect(
            find.byKey(const Key('next_button')).hitTestable(), findsOneWidget);
      }
    });

    testWidgets('in the largest text no word of any game is broken', (t) async {
      final all = {
        for (final type in ['match', 'order', 'memory'])
          for (final c in _all(type))
            if (type != 'order' || c.step['items'] != null)
              jsonEncode(Map.of(c.step)..remove('audio')): c,
      };
      expect(all.length, greaterThan(50));
      for (final c in all.values) {
        for (final size in const [Size(320, 520), _small]) {
          await _open(t, c, size, font: 2);
          expect(spoiledText(t), isEmpty, reason: '${c.lesson['id']} $size');
          expect(t.takeException(), isNull, reason: '${c.lesson['id']} $size');
        }
      }
    });

    testWidgets('every mark of a word stays on its tile', (t) async {
      final marks = RegExp('[\u064B-\u0652]');
      // آيات السورة نفسها: ما له ملف محفوظ منها.
      final all = {
        for (final type in ['match', 'order'])
          for (final c in _all(type))
            if (c.step['surah'] == 1 ||
                c.step['surah'] == 112 ||
                marks.hasMatch(jsonEncode([c.step['items'], c.step['pairs']])))
              jsonEncode(Map.of(c.step)..remove('audio')): c,
      };
      expect(all.length, greaterThan(10));
      for (final c in all.values) {
        for (final (size, font) in const [
          (_small, 1.0),
          (_phone, 1.0),
          (Size(320, 520), 2.0),
        ]) {
          final at = '${c.lesson['id']} $size ×$font';
          await _open(t, c, size, font: font);
          expect(await outsideCards(t), isEmpty, reason: at);
          for (var i = 0;
              find.byKey(Key('order_item_$i')).evaluate().isNotEmpty;
              i++) {
            await t.ensureVisible(find.byKey(Key('order_item_$i')));
            await t.pump();
            await t.tap(find.byKey(Key('order_item_$i')));
            await t.pumpAndSettle();
          }
          expect(await outsideCards(t), isEmpty, reason: '$at بعد الترتيب');
        }
      }
    });

    testWidgets('ordering: a taller phone never has more to scroll', (t) async {
      // البطاقات الأوسع لا تظهر إلا إن وسعتها الشاشة، فلا يزيد معها ما تحتها.
      for (final (id, count, font) in [
        ('q_a_01', 4, 1.0),
        ('q_a_01', 5, 1.0),
        ('q_a_01', 5, 1.3),
        ('q_a_04', 4, 1.3),
        ('a2_ar_14', null, 1.0),
        ('a2_ar_06', null, 1.0),
        ('fq_n_08', null, 1.0),
      ]) {
        final c = _all('order').firstWhere((c) => c.lesson['id'] == id);
        final step = {...c.step, if (count != null) 'count': count};
        var below = double.infinity;
        for (var tall = 440.0; tall <= 860; tall += 8) {
          await _open(t, (lesson: c.lesson, step: step), Size(360, tall),
              font: font);
          final more = _position(t).maxScrollExtent;
          // بلا ما فوق اللعبة: للصفحة نفسها هوامش تتسع على الشاشة الأطول.
          final now =
              more - t.getTopLeft(find.byKey(const Key('order_slot_0'))).dy;
          expect(now, lessThanOrEqualTo(below),
              reason: '$id $count ×$font: $tall');
          below = now;
          if (tall >= 600 && font == 1) expect(more, 0, reason: '$id $tall');
        }
      }
    });

    testWidgets('a word that moves up to its place pushes nothing down',
        (t) async {
      final c = _all('order').firstWhere((c) => c.lesson['id'] == 'a2_ar_14');
      Rect at(int i) => t.getRect(find.byKey(Key('order_slot_$i')));
      await _open(t, c, _phone);
      final before = [for (var i = 0; i < 3; i++) at(i)];
      // والكلمات المتجاورة بارتفاع واحد، علا تشكيلها أو لم يعلُ.
      expect({
        for (var i = 0; i < 3; i++)
          t.getSize(find.byKey(Key('order_item_$i'))).height
      }, hasLength(1));
      for (var i = 0; i < 3; i++) {
        await t.tap(find.byKey(Key('order_item_$i')));
        await t.pumpAndSettle();
        expect([for (var i = 0; i < 3; i++) at(i)], before, reason: '← $i');
        // ورقمها في وسطها.
        Finder within(Type type) => find
            .descendant(
                of: find.byKey(Key('order_slot_$i')),
                matching: find.byType(type))
            .first;
        expect(t.getCenter(within(IconBubble)).dy,
            closeTo(t.getCenter(within(DecoratedBox)).dy, 0.6));
      }
    });

    testWidgets('tracing: the pad never scrolls under the finger', (t) async {
      final all = _all('trace');
      expect(all, isNotEmpty);
      for (final c in all) {
        await _open(t, c, _small);
        expect(_position(t).maxScrollExtent, 0, reason: '${c.lesson['id']}');
      }
    });
  });

  testWidgets('every mark of a long answer stays in its row', (t) async {
    // أعلى التشكيل: ما فوق همزة أو شدة.
    final high = RegExp('[أآؤئ\u0651][\u064B-\u0652]');
    final all = {
      for (final c in _all('choose'))
        if (_options(c).any((o) => o.length > 8) &&
            _options(c).any((o) => o.contains(high)))
          '${_options(c)}': c,
    };
    expect(all.length, greaterThan(30));
    for (final c in all.values) {
      for (final (size, font) in const [
        (_small, 1.0),
        (Size(320, 520), 2.0),
      ]) {
        await _open(t, c, size, font: font);
        expect(await outsideCards(t), isEmpty,
            reason: '${c.lesson['id']} $size ×$font');
      }
    }
  });

  // «حروفي 5» فوق «ظ ع غ ف»: نقطتا الياء لا تختلطان بنقطة الغين.
  testWidgets('the dots of a title stay clear of the line under it', (t) async {
    final titled = {
      for (final l in _lessons)
        if (l['subtitle'] != null) '${l['title']} / ${l['subtitle']}': l,
    };
    expect(titled.length, greaterThan(40));
    final step =
        _questions.firstWhere((c) => _chars([c.step['audio']]) == 0).step;
    final near = <String>{};
    for (final font in [1.0, 2.0]) {
      for (final MapEntry(key: both, value: l) in titled.entries) {
        await _open(t, (lesson: l, step: step), _small, font: font);
        Future<Rect> ink(String line) => inkOnScreen(
            t,
            find.descendant(
                of: find.byType(AppBar), matching: find.text(l[line])));
        final title = await ink('title'), under = await ink('subtitle');
        if (title.bottom + 1 > under.top) near.add('$both ×$font');
      }
    }
    expect(near, isEmpty);
  });

  group('listening and reading', () {
    testWidgets('listen, repeat and reward keep their button on screen',
        (t) async {
      for (final type in ['listen', 'repeat']) {
        final all = _longest(_all(type),
            shape: (c) => '${c.lesson['band']}',
            length: (c) => _chars([c.step['prompt']]));
        for (final c in all) {
          await _open(t, c, _small);
          final button = type == 'listen' ? 'listen_button' : 'repeat_button';
          final box = t.getRect(find.byKey(Key(button)));
          expect(box.top, greaterThan(0), reason: '${c.lesson['id']}');
          expect(box.bottom, lessThan(_small.height),
              reason: '${c.lesson['id']}');
        }
      }
    });

    testWidgets('a passage: next at once, and a second tap hushes the narrator',
        (t) async {
      final c = _all('read').firstWhere((c) => c.step['audio'] != null);
      final narrator = _Narrator();
      await _open(t, c, _small, narrator: narrator);
      expect(
          find.byKey(const Key('next_button')).hitTestable(), findsOneWidget);
      final play = find.byKey(const Key('listen_button'));
      IconData? icon() => t
          .widget<Icon>(find.descendant(of: play, matching: find.byType(Icon)))
          .icon;
      expect(icon(), Icons.play_arrow_rounded);
      await t.tap(play);
      await t.pumpAndSettle();
      expect(narrator.played, [c.step['audio']]);
      expect(icon(), Icons.stop_rounded);
      await t.tap(play);
      await t.pumpAndSettle();
      expect(icon(), Icons.play_arrow_rounded);
      expect(narrator.played, hasLength(1));
    });

    testWidgets('a long hadith: verbatim, with an arrow down to its reference',
        (t) async {
      String matn(_Case c) =>
          (jsonDecode(File('assets/content/hadith/${c.step['hadith']}.json')
              .readAsStringSync()) as _Json)['matn'] as String;
      final all = _all('hadith')
        ..sort((a, b) => matn(a).length.compareTo(matn(b).length));

      await _open(t, all.first, _phone);
      expect(_more, findsNothing);
      expect(_position(t).maxScrollExtent, 0);

      await _open(t, all.last, _small);
      expect(t.widget<Text>(find.byKey(const Key('hadith_matn'))).data,
          matn(all.last));
      expect(
          find.byKey(const Key('next_button')).hitTestable(), findsOneWidget);
      expect(_inView(t, 'hadith_ref'), isFalse);
      for (var i = 0; i < 20 && _more.evaluate().isNotEmpty; i++) {
        await t.tap(_more);
        await t.pumpAndSettle();
      }
      expect(_more, findsNothing);
      expect(_inView(t, 'hadith_ref'), isTrue);
    });

    testWidgets(
        'in the largest text the lantern never breaks a word of a verse',
        (t) async {
      const word = 'والمستغفرينهم،';
      await _open(
          t,
          (
            lesson: _lesson('nashia'),
            step: {
              'type': 'ayah',
              'surah': 112,
              'ayah': 1,
              'words': [0],
              'prompt': 'كلام فيه كلمة طويلة: $word ثم كلام بعدها.',
            }
          ),
          const Size(320, 2000),
          font: 2);
      expect(find.textContaining(word), findsOneWidget);
      expect(spoiledText(t), isEmpty);
    });

    testWidgets('the longest lesson titles are never cut', (t) async {
      final all = _longest([
        for (final l in _lessons)
          if (l['band'] != 'buraem')
            (
              lesson: l,
              step: {
                'type': 'listen',
                'prompt': '⭐',
              }
            )
      ],
          shape: (c) => '${c.lesson['subtitle'] != null}',
          length: (c) =>
              max(_chars([c.lesson['title']]), _chars([c.lesson['subtitle']])),
          n: 4);
      for (final c in all) {
        await _open(t, c, _small);
        expect(_cut(t), isEmpty);
        final title = t.getRect(find.text(c.lesson['title'] as String).first);
        expect(title.left, greaterThanOrEqualTo(0));
        expect(title.right, lessThanOrEqualTo(_small.width));
      }
    });
  });

  group('a surah', () {
    final fatiha = (
      lesson: _lesson('nashia', title: 'الفاتحة'),
      step: <String, dynamic>{'type': 'surah', 'surah': 1},
    );

    /// موضع الآية الملوّنة الآن على الشاشة.
    Rect lit(WidgetTester t) {
      final text = find.descendant(
          of: find.byKey(const Key('ayahs')), matching: find.byType(RichText));
      final p = t.renderObject<RenderParagraph>(text);
      var at = 0;
      for (final s in (t.widget<Text>(find.byKey(const Key('ayahs'))).textSpan!
              as TextSpan)
          .children!
          .cast<TextSpan>()) {
        final end = at + s.text!.length;
        if (s.style!.backgroundColor != null) {
          return p
              .getBoxesForSelection(TextSelection(
                  baseOffset: at,
                  extentOffset: at + s.text!.trimRight().length))
              .map((b) => b.toRect())
              .reduce((a, b) => a.expandToInclude(b))
              .shift(p.localToGlobal(Offset.zero));
        }
        at = end;
      }
      fail('لا آية ملوّنة');
    }

    final play = find.byKey(const Key('surah_play'));
    final next = find.byKey(const Key('next_button'));

    testWidgets('the page follows the reciter down the surah', (t) async {
      final reciter = _Reciter();
      await _open(t, fatiha, _small, reciter: reciter);
      expect(_position(t).maxScrollExtent, greaterThan(100));
      await t.tap(play);
      await t.pumpAndSettle();
      final page = t.getRect(_scroll);
      for (var i = 0; i < 7; i++) {
        final ayah = lit(t);
        expect(ayah.top, greaterThanOrEqualTo(page.top - 1), reason: '$i');
        expect(ayah.bottom, lessThanOrEqualTo(page.bottom + 1), reason: '$i');
        reciter.finishAyah();
        await t.pumpAndSettle();
      }
      expect(_position(t).pixels, greaterThan(50));
      expect(next, findsOneWidget);
    });

    testWidgets('the page stays put while the child scrolls it', (t) async {
      final reciter = _Reciter();
      await _open(t, fatiha, _small, reciter: reciter);
      await t.tap(play);
      await t.pumpAndSettle();
      final finger = await t.startGesture(t.getCenter(_scroll));
      await finger.moveBy(const Offset(0, -40));
      await finger.moveBy(const Offset(0, -60));
      await t.pump();
      final at = _position(t).pixels;
      expect(at, greaterThan(40));
      reciter.finishAyah();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(_position(t).pixels, at);
      await finger.up();
      await t.pumpAndSettle();
    });

    testWidgets('a second tap pauses, and a third goes on from the same ayah',
        (t) async {
      final reciter = _Reciter();
      await _open(t, fatiha, _small, reciter: reciter);
      await t.tap(play);
      await t.pumpAndSettle();
      reciter.finishAyah();
      await t.pumpAndSettle();
      reciter.finishAyah();
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

      await t.tap(play);
      await t.pumpAndSettle();
      expect(reciter.stops, 1);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      // ما أُوقف في وسطه لا يُحسب سماعًا للسورة.
      expect(next, findsNothing);

      await t.tap(play);
      await t.pumpAndSettle();
      expect(reciter.started, hasLength(2));
      expect(reciter.started[1], reciter.started[0].sublist(2));
      for (var i = 2; i < 7; i++) {
        expect(next, findsNothing);
        reciter.finishAyah();
        await t.pumpAndSettle();
      }
      expect(next, findsOneWidget);
    });

    testWidgets('toddlers tap a lot: it never pauses the recitation',
        (t) async {
      final reciter = _Reciter();
      await _open(
          t,
          (
            lesson: _lesson('buraem'),
            step: <String, dynamic>{'type': 'surah', 'surah': 112},
          ),
          _small,
          reciter: reciter);
      await t.tap(play);
      await t.pumpAndSettle();
      await t.tap(play);
      await t.pumpAndSettle();
      expect(reciter.started, hasLength(1));
      expect(reciter.stops, 0);
      for (var i = 0; i < 5; i++) {
        reciter.finishAyah();
        await t.pumpAndSettle();
      }
      expect(next, findsOneWidget);
    });

    testWidgets('the number of an ayah is never split over two lines',
        (t) async {
      final step = {
        'type': 'ayah',
        'surah': 9,
        'ayah': 108,
        'words': [0],
        'prompt': 'شرح',
      };
      // بجوار آخر كلمة ما وسعهما السطر، وإلا نزل وحده كاملًا.
      for (final (size, font, together) in const [
        (_phone, 1.0, true),
        (Size(320, 520), 2.0, false),
      ]) {
        await _open(t, (lesson: _lesson('nashia'), step: step), size,
            quran: _LongWords(), font: font);
        expect(spoiledText(t), isEmpty, reason: '$size ×$font');
        final p = t.renderObject<RenderParagraph>(find.descendant(
            of: find.byKey(const Key('ayah_text')),
            matching: find.byType(RichText)));
        final text = p.text.toPlainText();
        double line(int at) => p
            .getBoxesForSelection(
                TextSelection(baseOffset: at, extentOffset: at + 1),
                boxHeightStyle: BoxHeightStyle.max)
            .first
            .top;
        expect(line(text.indexOf('﴿')) == line(text.indexOf(_LongWords.last)),
            together,
            reason: '$size ×$font');
      }
    });

    testWidgets('the lowest marks of an ayah stay on its card', (t) async {
      final step = {
        'type': 'ayah',
        'surah': 9,
        'ayah': 60,
        'words': [0],
        'prompt': 'شرح',
      };
      // تنوين تحت ميم، وميم المصحف الصغيرة تحتها: أنزل ما في خطه.
      for (final end in ['نسيمٍ', 'نسيمٌۭ']) {
        for (final (size, font) in const [
          (_phone, 1.0),
          (Size(320, 1400), 2.0),
        ]) {
          await _open(t, (lesson: _lesson('nashia'), step: step), size,
              quran: _LongWords(end), font: font);
          expect(find.byKey(const Key('ayah_text')), findsOneWidget);
          expect(await outsideCards(t), isEmpty, reason: '$end $size ×$font');
        }
      }
    });

    testWidgets('one ayah: a second tap stops it', (t) async {
      final reciter = _Reciter();
      await _open(
          t,
          (
            lesson: {..._lesson('nashia'), 'source_type': 'scholars'},
            step: <String, dynamic>{
              'type': 'ayah',
              'surah': 112,
              'ayah': 4,
              'words': [1, 2],
              'prompt': 'شرح',
            },
          ),
          _small,
          reciter: reciter);
      final play = find.byKey(const Key('ayah_play'));
      await t.tap(play);
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
      await t.tap(play);
      await t.pumpAndSettle();
      expect(reciter.stops, 1);
      expect(reciter.started, hasLength(1));
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });
  });

  group('the arrow', () {
    Future<void> show(WidgetTester t, double height) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = _small;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: MoreBelow(
            child: SingleChildScrollView(
                child: SizedBox(height: height, width: double.infinity)),
          ),
        ),
      ));
      await t.pumpAndSettle();
    }

    testWidgets('shows while something is below, and leaves at the end',
        (t) async {
      await show(t, 1000);
      expect(_more, findsOneWidget);
      await t.tap(_more);
      await t.pumpAndSettle();
      expect(_position(t).pixels, 1000 - _small.height);
      expect(_more, findsNothing);
      await t.drag(_scroll, const Offset(0, 200));
      await t.pumpAndSettle();
      expect(_more, findsOneWidget);
    });

    testWidgets('a page that fits, or almost fits, has none', (t) async {
      await show(t, 400);
      expect(_more, findsNothing);
      await show(t, _small.height + MoreBelow.slack);
      expect(_more, findsNothing);
      // كبرت الصفحة بعد أن ظهرت (صورة أو آية وصلت من المصدر).
      await show(t, _small.height + 60);
      expect(_more, findsOneWidget);
    });
  });
}
