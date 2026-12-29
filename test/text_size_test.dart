import 'package:buraq/app.dart';
import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/core/widgets/chip_wrap.dart';
import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/core/widgets/name_chip.dart';
import 'package:buraq/core/widgets/side_by_side.dart';
import 'package:buraq/core/widgets/text_fit.dart';
import 'package:buraq/core/widgets/whole_words.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/home_shared.dart';
import 'package:buraq/features/home/sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/ink.dart';
import 'helpers/large_text.dart';
import 'helpers/whole_app.dart';

/// أندرويد 14 على أكبر خط: الكبير فيه يكبر أقل من الصغير.
class _Android14 extends TextScaler {
  const _Android14();

  static const _sizes = [
    (8.0, 16.0),
    (10.0, 20.0),
    (12.0, 24.0),
    (14.0, 26.0),
    (18.0, 30.0),
    (24.0, 36.0),
    (30.0, 38.0),
    (100.0, 100.0),
  ];

  @override
  double scale(double size) => _sizes.firstWhere((s) => s.$1 == size).$2;

  @override
  double get textScaleFactor => 2;
}

void main() {
  useWholeApp();

  const largest = TextScaler.linear(2);

  test('small words double, and titles grow by as much, not twice', () {
    const text = AppTextScaler(largest);
    expect(text.scale(13), 26);
    expect(text.scale(14), 28);
    expect(text.scale(17), 31);
    expect(text.scale(30), 44);
    const middle = AppTextScaler(TextScaler.linear(1.5));
    expect(middle.scale(14), 21);
    expect(middle.scale(30), 37);
  });

  test('nothing is larger than what the phone asked for', () {
    for (final size in [8.0, 10.0, 12.0, 14.0, 18.0, 24.0, 30.0]) {
      expect(const AppTextScaler(_Android14()).scale(size),
          const _Android14().scale(size));
      expect(const AppTextScaler(TextScaler.linear(0.85)).scale(size),
          closeTo(size * 0.85, 1e-9));
      expect(const AppTextScaler(TextScaler.noScaling).scale(size), size);
    }
  });

  test('"larger text" adds to the phone\'s size, up to the largest', () {
    expect(const AppTextScaler(TextScaler.noScaling, larger: true).scale(20),
        closeTo(23, 1e-9));
    const both = AppTextScaler(largest, larger: true);
    expect(both.scale(14), 28);
    expect(both.scale(30), 44);
    // وهاتف يكبّر فوق الضعف لا تنكسر عليه الشاشات.
    expect(const AppTextScaler(TextScaler.linear(3)).scale(30), 44);
  });

  test('it changes only with the phone or the switch', () {
    // لا const هنا: المقصود كائنان متساويان لا كائن واحد.
    // ignore: prefer_const_constructors
    final one = AppTextScaler(TextScaler.linear(1.3));
    expect(one, const AppTextScaler(TextScaler.linear(1.3)));
    expect(one.hashCode, const AppTextScaler(TextScaler.linear(1.3)).hashCode);
    expect(one, isNot(const AppTextScaler(TextScaler.linear(1.4))));
    expect(
        one, isNot(const AppTextScaler(TextScaler.linear(1.3), larger: true)));
  });

  group('words side by side', () {
    const style = TextStyle(
        fontFamily: 'Baloo', fontSize: 20, fontWeight: FontWeight.w800);
    const names = ['الفجر', 'المغرب'];

    Future<BuildContext> at(WidgetTester t, TextScaler scaler) async {
      await t.pumpWidget(MediaQuery(
        data: MediaQueryData(textScaler: scaler),
        child: const Directionality(
            textDirection: TextDirection.rtl, child: SizedBox()),
      ));
      return t.element(find.byType(SizedBox));
    }

    testWidgets('are all drawn at one size, as large as the widest allows',
        (t) async {
      final context = await at(t, const AppTextScaler(largest));
      double widest(double size) =>
          textWidth(context, 'المغرب', style.copyWith(fontSize: size));
      final roomy = widest(20) + 1;
      expect(sizeToFit(context, names, style, roomy), 20);
      for (final width in [roomy * 0.8, roomy * 0.5, roomy * 0.2]) {
        final size = sizeToFit(context, names, style, width);
        expect(widest(size), inInclusiveRange(width - 3, width));
      }
    });

    testWidgets('need room for the widest word, not for a whole name',
        (t) async {
      final context = await at(t, TextScaler.noScaling);
      expect(widestWord(context, ['هدف اليوم', 'أيام متتالية'], style),
          textWidth(context, 'متتالية', style));
    });

    testWidgets('of a title take the lines they need before they shrink',
        (t) async {
      const title = 'أهلًا يا عبد الرحمن';
      final word =
          widestWord(await at(t, const AppTextScaler(largest)), [title], style);
      Future<(double, int)> inside(double width) async {
        await t.pumpWidget(MediaQuery(
          data: const MediaQueryData(textScaler: AppTextScaler(largest)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SizedBox(
                  width: width, child: const WholeWords(title, style: style)),
            ),
          ),
        ));
        final shown = t.widget<EmojiText>(find.byType(EmojiText)).style!;
        final line = textHeight(
            t.element(find.byType(EmojiText)), 'أهلًا', shown, word * 4);
        final lines = t.getSize(find.byType(EmojiText)).height / line;
        return (shown.fontSize!, lines.round());
      }

      expect(await inside(word * 4), (20, 1));
      expect(await inside(word + 1), (20, 3));
      expect((await inside(word / 2)).$1, inInclusiveRange(7, 10));
    });

    testWidgets('go under each other when half the width is not enough',
        (t) async {
      const first = Key('first');
      const second = Key('second');
      Future<(Rect, Rect)> inside(double width) async {
        await t.pumpWidget(Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox(
              width: width,
              child: const SideBySide(SizedBox(key: first, height: 50),
                  SizedBox(key: second, height: 50),
                  least: 100),
            ),
          ),
        ));
        return (t.getRect(find.byKey(first)), t.getRect(find.byKey(second)));
      }

      final (right, left) = await inside(212);
      expect(
          [right.width, left.width, right.left - left.right], [100, 100, 12]);
      expect(right.top, left.top);
      final (above, below) = await inside(211);
      expect(
          [above.width, below.width, below.top - above.bottom], [211, 211, 12]);
    });

    testWidgets('a long name takes two lines only when one is too small',
        (t) async {
      const name = 'ما لا يسع الطفل جهله';
      final usual = await at(t, TextScaler.noScaling);
      final full = textWidth(usual, name, style);

      /// عدد أسطر [name] في هذا العرض، وحجمه على الشاشة.
      (int, double) shown(BuildContext context, String name, double width) {
        final named = nameStyle(context, name, style, width);
        final scaler = MediaQuery.textScalerOf(context);
        expect(widestWord(context, [name], named), lessThanOrEqualTo(width),
            reason: 'كلمة مكسورة');
        final p = TextPainter(
            text: TextSpan(text: name, style: named),
            textDirection: TextDirection.rtl,
            textScaler: scaler)
          ..layout(maxWidth: width);
        final lines = p.computeLineMetrics().length;
        p.dispose();
        return (lines, scaler.scale(named.fontSize!));
      }

      expect(shown(usual, name, full + 2), (1, 20));
      final (one, smaller) = shown(usual, name, full * 0.85);
      expect(one, 1);
      expect(smaller, closeTo(17, 0.3));
      expect(shown(usual, name, full * 0.7), (2, 20));
      // كلمة واحدة لا تنقسم، فتصغر.
      final word = textWidth(usual, 'الرئيسية', style);
      expect(shown(usual, 'الرئيسية', word / 2).$1, 1);

      final large = await at(t, const AppTextScaler(largest));
      final (two, larger) = shown(large, name, full * 0.8);
      expect(two, 2);
      expect(larger, greaterThan(26));
    });

    testWidgets('world tiles grow only for a name on two lines', (t) async {
      Future<double> tile(double scale) async {
        await t.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
                textScaler: AppTextScaler(TextScaler.linear(scale))),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: ListView(children: const [
                    WorldGrid(
                        sections: appSections,
                        iconSize: 70,
                        titleSize: 19,
                        gap: 14,
                        ratio: 1.1),
                  ]),
                ),
              ),
            ),
          ),
        ));
        return t.getSize(find.byType(WorldTile).first).height;
      }

      expect(await tile(1), closeTo(153 / 1.1, 0.01));
      expect(await tile(2), greaterThan(180));
    });

    testWidgets('a name chip takes as many lines as its name needs', (t) async {
      var taps = 0;
      const name = 'السيرة: من المولد إلى البعثة';
      Future<Size> chip(double width) async {
        await t.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: AppTextScaler(largest)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: Wrap(children: [
                    NameChip(name, emoji: '🏅', onTap: () => taps++)
                  ]),
                ),
              ),
            ),
          ),
        ));
        final p = t.renderObject<RenderParagraph>(find.descendant(
            of: find.text(name), matching: find.byType(RichText)));
        expect(p.size.height, greaterThanOrEqualTo(p.textSize.height),
            reason: '$width');
        return t.getSize(find.byType(NameChip));
      }

      final wide = await chip(600);
      expect(wide.height, greaterThanOrEqualTo(48));
      // كل عرض: لا يهم أين انقسم السطر.
      for (var w = 330.0; w > 150; w -= 7) {
        expect((await chip(w)).height, greaterThan(wide.height));
      }
      await t.tap(find.text(name));
      expect(taps, 1);
    });

    testWidgets('names in rows stand close, and what is tapped has its room',
        (t) async {
      Future<Size> chip({VoidCallback? onTap}) async {
        await t.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: Center(child: NameChip('الشمس', onTap: onTap))),
        ));
        return t.getSize(find.byType(NameChip));
      }

      expect((await chip()).height, 36);
      expect((await chip(onTap: () {})).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a line is as large as its box allows, with no broken word',
        (t) async {
      const text = 'المس القطعة مرتين لتشتريها بنجومك';
      final large = await at(t, const AppTextScaler(largest));
      for (final (w, h) in [(300.0, 54.0), (300.0, 30.0), (90.0, 200.0)]) {
        final box = BoxConstraints(maxWidth: w, maxHeight: h);
        final filled = styleToFill(large, text, style, box);
        expect(textHeight(large, text, filled, w), lessThanOrEqualTo(h));
        expect(widestWord(large, [text], filled), lessThanOrEqualTo(w));
        final more = filled.copyWith(fontSize: filled.fontSize! + 1);
        expect(
            textHeight(large, text, more, w) > h ||
                widestWord(large, [text], more) > w,
            isTrue,
            reason: 'يمكن أن يكبر');
      }
      const room = BoxConstraints(maxWidth: 2000, maxHeight: 200);
      expect(styleToFill(large, text, style, room).fontSize, style.fontSize);
    });

    testWidgets('have room that grows with them', (t) async {
      expect(textGrowth(await at(t, TextScaler.noScaling)), 1);
      expect(textGrowth(await at(t, const AppTextScaler(largest))), 2);
    });
  });

  group('in the largest text', () {
    Future<void> show(WidgetTester t, double scale, Widget child) =>
        t.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQueryData(
                  textScaler: AppTextScaler(TextScaler.linear(scale))),
              child: Scaffold(
                  body: Center(child: SizedBox(width: 260, child: child))),
            ),
          ),
        ));

    testWidgets('the words of a button stay in its middle, off its edges',
        (t) async {
      const text = 'ابدأ المستوى الجديد الآن';
      const words = Text(text, style: TextStyle(fontSize: 20));
      void tap() {}
      for (final button in [
        FilledButton(onPressed: tap, child: words),
        OutlinedButton(onPressed: tap, child: words),
        TextButton(onPressed: tap, child: words),
        FilledButton.icon(
            onPressed: tap, icon: const Icon(Icons.add), label: words),
      ]) {
        await show(t, 2, button);
        final p = t.renderObject<RenderParagraph>(find.descendant(
            of: find.text(text), matching: find.byType(RichText)));
        final lines = p.getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: text.length));
        final tops = {for (final l in lines) l.top.round()};
        expect(tops.length, greaterThan(1));
        for (final top in tops) {
          final line = lines
              .where((l) => l.top.round() == top)
              .map((l) => l.toRect())
              .reduce((a, b) => a.expandToInclude(b));
          expect(line.center.dx, closeTo(p.size.width / 2, 4),
              reason: '$button');
        }
        final shape = t.getRect(find.descendant(
            of: find.byWidget(button), matching: find.byType(Material)));
        final inside = t.getRect(find.text(text));
        expect(inside.top - shape.top, greaterThanOrEqualTo(4));
        expect(shape.bottom - inside.bottom, greaterThanOrEqualTo(4));
      }
    });

    testWidgets('rows of choices never touch', (t) async {
      List<Widget> choices() => [
            for (final n in ['البراعم', 'الأطفال', 'الناشئة', 'المراهقون'])
              ChoiceChip(label: Text(n), selected: false, onSelected: (_) {}),
          ];
      List<Rect> shown() => [
            for (final chip in find.byType(ChoiceChip).evaluate())
              t.getRect(find
                  .descendant(
                      of: find.byWidget(chip.widget),
                      matching: find.byType(Material))
                  .first),
          ];
      for (final scale in [1.0, 1.15, 1.3, 1.5, 2.0]) {
        await show(t, scale, ChipWrap(children: choices()));
        final all = shown();
        final rows = {for (final r in all) r.top.round()}.toList()..sort();
        expect(rows.length, greaterThan(1));
        for (final (i, top) in rows.indexed.skip(1)) {
          final above = all.where((r) => r.top.round() == rows[i - 1]);
          for (final r in above) {
            expect(top - r.bottom, greaterThan(7), reason: 'خط $scale');
          }
        }
      }
      // وبالخط المعتاد كل شيء في مكانه.
      await show(t, 1, ChipWrap(children: choices()));
      final kept = shown();
      await show(t, 1, Wrap(spacing: 8, children: choices()));
      expect(kept, shown());
    });

    testWidgets('the number on the lock leaves the lock in sight', (t) async {
      final box = QuestionBox([
        ParentQuestion(text: 'لماذا نصوم؟', askedAt: DateTime(2026, 12, 5)),
      ]);
      // كم يغطي الرقم من القفل، وارتفاع الرقم.
      Future<(double, double)> at(double scale) async {
        await show(t, scale, Center(child: ParentLockButton(questions: box)));
        final badge = find.byKey(const Key('lock_waiting'));
        final lock = t.getRect(find.byIcon(Icons.lock_outline));
        final number = t.getRect(find
            .descendant(of: badge, matching: find.byType(DecoratedBox))
            .first);
        final both = lock.intersect(number);
        return (
          both.width * both.height / (lock.width * lock.height),
          number.height
        );
      }

      final (usual, height) = await at(1);
      expect(usual, lessThan(0.3));
      final (large, taller) = await at(2);
      expect(large, lessThanOrEqualTo(usual));
      expect(taller, greaterThan(height * 1.4));
    });
  });

  testWidgets('the whole app follows it, with the switch and without',
      (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final home = find.byType(HomeScreen);
    await openApp(t, 9, DateTime(2026, 12, 6, 12), shows: home);
    TextScaler now() => MediaQuery.textScalerOf(t.element(home));
    expect(now().scale(30), closeTo(34.2, 1e-9));
    app.read(bigTextProvider.notifier).state = true;
    await t.pump();
    expect(now().scale(30), closeTo(34.2 * 1.15, 1e-9));
    await closeApp(t);
  });

  testWidgets('the five prayers share one row, or two when their names grow',
      (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, 9, DateTime(2026, 12, 6, 12),
        shows: find.byType(HomeScreen));
    Future<(int, double)> at(double width, double text) async {
      t.view.physicalSize = Size(width, 3600);
      t.platformDispatcher.textScaleFactorTestValue = text;
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final places = [
        for (final p in Prayer.values) t.getCenter(key('prayer_${p.name}')),
      ];
      final sizes = textSizes(t);
      final shown = {for (final p in Prayer.values) sizes[p.label]!};
      expect(shown, hasLength(1));
      for (final (i, place) in places.indexed.skip(1)) {
        // من اليمين إلى اليسار، ثم الصف الذي تحته.
        final before = places[i - 1];
        expect(
            place.dy == before.dy ? place.dx < before.dx : place.dy > before.dy,
            isTrue);
      }
      return ({for (final p in places) p.dy}.length, shown.single);
    }

    for (final width in [320.0, 360.0, 411.0]) {
      expect(await at(width, 1), (1, 14));
      final (rows, size) = await at(width, 2);
      expect(rows, 2);
      expect(size, greaterThan(24));
      // وعنوان البطاقة لا يلمس العدد الذي بجانبه.
      final count = t.getRect(find
          .ancestor(
              of: key('prayer_today_count'), matching: find.byType(Container))
          .first);
      expect(t.getRect(find.text('صلواتي اليوم')).left - count.right,
          greaterThanOrEqualTo(6));
    }
    expect((await at(411, 1.3)).$1, 1);
    expect((await at(800, 2)).$1, 1);
    await closeApp(t);
  });

  testWidgets('the dates of an occasion have the width of its card', (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, 9, DateTime(2026, 12, 6, 12),
        shows: find.byType(HomeScreen));
    await goTo(t, '/parent/occasions');
    Future<double> lines(double width, double text) async {
      t.view.physicalSize = Size(width, 3600);
      t.platformDispatcher.textScaleFactorTestValue = text;
      await t.pump();
      final dates = t.renderObject<RenderParagraph>(find.descendant(
          of: find.textContaining('مارس 2027').first,
          matching: find.byType(RichText)));
      return dates.size.height / dates.textScaler.scale(14) / 1.5;
    }

    expect((await lines(360, 1)).round(), lessThanOrEqualTo(2));
    expect((await lines(320, 2)).round(), lessThanOrEqualTo(5));
    await closeApp(t);
  });

  // اللقب حتى 12 حرفًا، وقد يكون كلمة واحدة.
  for (final age in [3, 6, 9, 13]) {
    for (final name in ['عبد الرحمن', 'عبدالرحمن']) {
      testWidgets('at age $age "$name" is greeted by the whole name',
          (t) async {
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await openApp(t, age, DateTime(2026, 12, 6, 12),
            name: name,
            shows: find.byType(HomeScreen),
            screen: const Size(320, 568));
        expect(spoiledText(t).where((s) => s.contains(name)), isEmpty);
        final greeting = textSizes(t)
            .entries
            .singleWhere((s) => s.key.replaceAll('\n', ' ').contains(name));
        expect(greeting.value, greaterThan(17), reason: greeting.key);
        await closeApp(t);
      });
    }
  }

  testWidgets('a size chosen while the app is open reaches the screens',
      (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, 9, DateTime(2026, 12, 6, 12),
        shows: find.byType(HomeScreen));
    double name() => t.getSize(find.text('يا نجمة')).height;
    final usual = name();
    t.platformDispatcher.textScaleFactorTestValue = 2;
    await t.pump();
    expect(name(), greaterThan(usual * 1.3));
    t.platformDispatcher.textScaleFactorTestValue = 1;
    await t.pump();
    expect(name(), usual);
    await closeApp(t);
  });

  testWidgets('the marks of a word stay on its card, in both fonts', (t) async {
    // كلام عادي بخط المصحف أيضًا: فوقه علامة وقف، أو تحته تنوين أو ميم صغيرة.
    const words = {
      'Baloo': [
        'قلم',
        'النبأ',
        'أُحِبُّ',
        'صفًّا',
        'خطأً',
        'هدفًا',
        'تَوَقَّفَ',
        'بِوُضُوحٍ'
      ],
      'AmiriQuran': [
        'قلم',
        'كلمةٌ ۖ ثم كلمةٌ',
        'قلمٍ',
        'نسيمٍ',
        'نسيمٌۭ',
        'مزيجٌۭ',
        'خطأٌۭ',
      ],
    };
    for (final MapEntry(key: font, value: all) in words.entries) {
      for (final (size, height) in const [
        (20.0, 1.2),
        (34.0, 1.2),
        (22.0, 1.9)
      ]) {
        for (final scale in const [1.0, 2.0]) {
          final style = TextStyle(
              fontFamily: font,
              fontSize: size,
              height: height,
              fontWeight: FontWeight.w800);
          await t.pumpWidget(MaterialApp(
            theme: AppTheme.light(),
            builder: (context, page) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: page!),
            home: Scaffold(
              body: Wrap(children: [
                for (final word in all)
                  Builder(
                    builder: (context) => Container(
                      margin: const EdgeInsets.all(20),
                      padding: roomForMarks(context, [word], style, 0) +
                          const EdgeInsets.symmetric(horizontal: 20),
                      decoration: const BoxDecoration(color: Colors.white),
                      child: Text(word, style: style),
                    ),
                  ),
              ]),
            ),
          ));
          expect(await outsideCards(t), isEmpty, reason: '$font $size ×$scale');
        }
      }
    }
  });
}
