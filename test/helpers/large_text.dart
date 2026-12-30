import 'dart:math';
import 'dart:ui' show BoxHeightStyle;

import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'font_glyphs.dart';
import 'ink.dart';
import 'whole_app.dart';

/// كلمة، لا رمز ولا حرف مفرد (ولو مُدّ طرفاه «ـجـ»).
final _word = RegExp(r'[\u0621-\u063A\u0641-\u064A]{2}');

/// الكلام المكتوب في [p]، لا ما يقوله عنه قارئ الشاشة.
String _words(RenderParagraph p) =>
    p.text.toPlainText(includeSemanticsLabels: false);

/// حيث يقع حبر [p]، لا مربع سطوره: في خطنا تعلو همزة «أ» السطر بحجم الخط كله،
/// وينزل ذيل «ي» بأقل من نصفه، ولو كان السطر أقصر من ذلك أو أطول.
Rect _ink(RenderParagraph p) {
  final size = p.textScaler.scale(p.text.style?.fontSize ?? 14);
  final first = p.getDryBaseline(p.constraints, TextBaseline.alphabetic) ?? 0;
  final ends = p
      .getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: _words(p).length),
          boxHeightStyle: BoxHeightStyle.max)
      .map((box) => box.bottom);
  final last =
      ends.isEmpty ? first : first + ends.reduce(max) - ends.reduce(min);
  return Rect.fromLTRB(0, first - size, p.size.width, last + size * 0.45);
}

/// هل يقصّ ما حول [p] شيئًا منه: شريط أو بطاقة أو حافة الشاشة؟ (وما في قائمة
/// يصل إليه من يمرّرها.)
bool _clipped(RenderParagraph p) {
  // طرفا السطر فارغان، فلا يضرّ أن يُقصّ منهما هذا القدر.
  const side = 4.0, spare = 1.0;
  final ink = _ink(p);
  RenderObject child = p;
  while (true) {
    final parent = child.parent;
    final screen = parent is! RenderObject || parent is RenderView;
    final clip = screen
        ? Offset.zero & p.owner!.rootNode!.paintBounds.size
        : parent.describeApproximatePaintClip(child);
    final list = parent is RenderAbstractViewport ? parent : null;
    // ignore: avoid_dynamic_calls
    final Axis? along = list == null ? null : (list as dynamic).axis;
    if (clip != null) {
      final text = MatrixUtils.transformRect(
          p.getTransformTo(screen ? null : parent), ink);
      if (along != Axis.horizontal &&
          (text.left < clip.left - side || text.right > clip.right + side)) {
        return true;
      }
      if (along != Axis.vertical &&
          (text.top < clip.top - spare || text.bottom > clip.bottom + spare)) {
        return true;
      }
    }
    if (screen || list != null) return false;
    child = parent;
  }
}

/// الكلام الذي يراه الطفل الآن، لا ما بقي تحته من شاشات.
Iterable<RenderParagraph> _texts(WidgetTester t) =>
    t.renderObjectList<RenderParagraph>(find.byType(RichText));

/// السطور التي يقع فيها الكلام من [start] إلى [end]: أعلى كل سطر.
Set<int> _lines(RenderParagraph p, int start, int end) => p
    .getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end),
        boxHeightStyle: BoxHeightStyle.max)
    .map((box) => box.top.round())
    .toSet();

/// كلام لا يُقرأ كما هو: قُطع بنقاط، أو مكانه أقصر منه، أو انكسرت فيه كلمة.
Set<String> spoiledText(WidgetTester t) {
  final out = <String>{};
  for (final p in _texts(t)) {
    final text = _words(p);
    if (p.didExceedMaxLines ||
        p.size.height < p.textSize.height - 1 ||
        p.size.width < p.textSize.width - 1 ||
        // الحروف وحدها تطير على بالوناتها من خارج الشاشة.
        text.contains(_word) && _clipped(p)) {
      out.add('مقطوع: «$text»');
      continue;
    }
    // السطر ينقسم بعد الشرطة («hadith-api» و«4–8») كما ينقسم بعد المسافة.
    for (final word in RegExp(r'[^\s–-]+').allMatches(text)) {
      if (_lines(p, word.start, word.end).length > 1) {
        out.add('مكسور: «${word[0]}» في «$text»');
      }
    }
  }
  return out;
}

/// ما يُقرأ لكنه غير مرتّب: كلام زر مال إلى جانب، أو لمس حافة الزر من فوق أو تحت،
/// أو صفوف اختيارات تلاصقت.
Iterable<String> _untidy(WidgetTester t) sync* {
  Iterable<RenderObject> under(RenderObject o) sync* {
    final children = <RenderObject>[];
    o.visitChildren(children.add);
    for (final child in children) {
      yield child;
      yield* under(child);
    }
  }

  for (final button in find.bySubtype<ButtonStyleButton>().evaluate()) {
    final shape = t.getRect(find
        .descendant(
            of: find.byWidget(button.widget), matching: find.byType(Material))
        .first);
    for (final p in under(button.renderObject!).whereType<RenderParagraph>()) {
      final text = _words(p);
      final ink = MatrixUtils.transformRect(p.getTransformTo(null), _ink(p));
      if (text.contains(_word) &&
          (ink.top < shape.top + 2 || ink.bottom > shape.bottom - 2)) {
        yield 'على الحافة: «$text»';
      }
      if (p.textAlign != TextAlign.center &&
          _lines(p, 0, text.length).length > 1) {
        yield 'مائل: «$text»';
      }
    }
  }
  final chips = [
    for (final chip in find.byType(RawChip).evaluate())
      t.getRect(find
          .descendant(
              of: find.byWidget(chip.widget), matching: find.byType(Material))
          .first),
  ];
  for (final above in chips) {
    for (final below in chips) {
      final gap = below.top - above.bottom;
      if (gap > -1 && gap < 4 && below.overlaps(above.inflate(4))) {
        yield 'متلاصق: اختيارات';
      }
    }
  }
}

/// ما يلمس حافة الشاشة من يمينها أو شمالها: كلام، أو بطاقة مستديرة. (وما في صف يُسحب
/// إلى جانبه يصل إليه من يسحبه.)
Iterable<String> _onTheEdge(WidgetTester t) sync* {
  const beside = 8.0, around = 4.0;
  final wide = t.getSize(find.byType(MaterialApp)).width;
  bool slides(RenderObject o) {
    for (RenderObject? up = o.parent; up != null; up = up.parent) {
      // ignore: avoid_dynamic_calls
      if (up is RenderAbstractViewport &&
          (up as dynamic).axis == Axis.horizontal) {
        return true;
      }
    }
    return false;
  }

  bool touches(RenderObject o, Rect at, double room) {
    final seen = MatrixUtils.transformRect(o.getTransformTo(null), at);
    return (seen.left < room || seen.right > wide - room) && !slides(o);
  }

  for (final p in _texts(t)) {
    final text = _words(p);
    if (!text.contains(_word)) continue;
    final boxes = [
      for (final word in RegExp(r'\S+').allMatches(text))
        ...p.getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end)),
    ].map((box) => box.toRect());
    if (boxes.isNotEmpty &&
        touches(p, boxes.reduce((a, b) => a.expandToInclude(b)), beside)) {
      yield 'على حافة الشاشة: «$text»';
    }
  }
  // (وشريط يملأ عرض الشاشة أعلاها أو أسفلها ليس مستديرًا من زواياه الأربع.)
  for (final box in find.byType(DecoratedBox).evaluate()) {
    final shape = (box.widget as DecoratedBox).decoration;
    if (shape is! BoxDecoration || shape.borderRadius == null) continue;
    final round = shape.borderRadius!.resolve(TextDirection.rtl);
    final o = box.renderObject! as RenderBox;
    if ([round.topLeft, round.topRight, round.bottomLeft, round.bottomRight]
            .every((corner) => corner.x > 0) &&
        (shape.color ?? shape.border ?? shape.gradient) != null &&
        touches(o, Offset.zero & o.size, around)) {
      yield 'على حافة الشاشة: بطاقة ${o.size.width}×${o.size.height}';
    }
  }
}

/// ما يُترك لخط الهاتف: كلام بغير خطّي التطبيق، أو حرف أو رمز ليس فيهما. فيرسمه كل
/// هاتف بشكل، والقديم مربعًا فارغًا.
Iterable<String> _inPhonesFont(WidgetTester t) sync* {
  Iterable<(String, String?)> pieces(InlineSpan span, String? font) sync* {
    if (span is! TextSpan) return;
    final own = span.style?.fontFamily ?? font;
    if (span.text case final text?) yield (text, own);
    for (final part in span.children ?? const <InlineSpan>[]) {
      yield* pieces(part, own);
    }
  }

  for (final p in _texts(t)) {
    for (final (text, font) in pieces(p.text, null)) {
      if (text.trim().isEmpty || font == 'MaterialIcons') continue;
      if (!appGlyphs.containsKey(font)) {
        yield 'بخط الهاتف ($font): «$text»';
      } else if (notDrawn(text, font!) case final signs when signs.isNotEmpty) {
        yield 'ليس في خطنا: ${signs.join(' ')} في «$text»';
      }
    }
  }
}

/// حجم كل كلام كما يراه الطفل: بعد تكبير الهاتف، وبعد ما صُغّر ليسعه مكانه.
Map<String, double> textSizes(WidgetTester t) {
  final out = <String, double>{};
  for (final p in _texts(t)) {
    final size = p.text.style?.fontSize;
    if (size == null) continue;
    final up = p.getTransformTo(null).getColumn(1);
    out.update(
        _words(p), (old) => min(old, p.textScaler.scale(size) * up.length),
        ifAbsent: () => p.textScaler.scale(size) * up.length);
  }
  return out;
}

/// أقل حجم يُقبل لـ[text] مع أكبر خط، وحجمه المعتاد [usual]: لا يصغر شيء، والكلمة
/// الصغيرة تكبر حتى تصير واضحة. (والرموز والحروف المفردة رسوم في مكانها، كحروف
/// البالونات.)
double _least(String text, double usual) {
  const clear = 22.0;
  if (text.contains(_word)) return max(usual * 0.95, min(clear, usual * 1.15));
  return text.contains(RegExp('[0-9]')) ? usual * 0.95 : 0;
}

/// أسماء إخوة ظهرت بأحجام مختلفة، فبدا بعضها أهم من بعض.
Iterable<String> _uneven(Map<String, double> sizes) sync* {
  for (final names in [
    [for (final p in Prayer.values) p.label],
    ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'],
  ]) {
    final shown = {
      for (final n in names)
        if (sizes[n] case final size?) n: size.toStringAsFixed(1),
    };
    if (shown.values.toSet().length > 1) yield 'متفاوت: $shown';
  }
}

/// هاتف صغير، والشاشة التي تبقى منه لمن كبّر «حجم العرض» إلى آخره.
const _phone = Size(360, 640), _narrow = Size(320, 568);

/// يفتح التطبيق على هاتف صغير لطفل عمره [age]، وينظر إلى ما يفتحه [walk]: بالخط
/// المعتاد، ثم بأكبر خط في أندرويد (ضعف المعتاد). كل كلمة كاملة، ولا كلمة أصغر مما
/// كانت. و[first]: ما حُفظ قبل أن يُفتح التطبيق. و[day]: يوم عادي إن لم يُذكر.
Future<void> readsWell(
    WidgetTester t, int age, Future<void> Function(Look look) walk,
    {Future<void> Function()? first,
    DateTime? day,
    List<Override> also = const []}) async {
  final lost = <String>{};
  var at = 'البداية';
  final report = FlutterError.onError;
  FlutterError.onError = (d) {
    final line = RegExp(r'lib/\S+\.dart:\d+').firstMatch('$d')?[0];
    lost.add('$at: ${d.exceptionAsString().split('\n').first} ($line)');
  };

  // ما فوق كل شيء الآن: النافذة المفتوحة، أو الشاشة إن لم تُفتح نافذة.
  Iterable<ScrollPosition> lists() => t
      .stateList<ScrollableState>(find.byType(Scrollable))
      .where((s) => ModalRoute.of(s.context)?.isCurrent ?? true)
      .map((s) => s.position)
      .where((p) => p.axis == Axis.vertical && p.hasContentDimensions);

  void toTop() {
    for (final p in lists()) {
      p.jumpTo(0);
    }
  }

  // حتى يهدأ ما تحرّك، ويظهر ما خرج من الشاشة ثم عاد: يُقرأ من جديد.
  Future<void> shown() async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    if (work.now.isNotEmpty) await settle(t);
  }

  // حتى آخر الصفحة، شاشة بعد شاشة.
  Future<void> eachPage(Future<void> Function() look) async {
    toTop();
    await shown();
    while (true) {
      await look();
      final below = lists().where((p) => p.pixels < p.maxScrollExtent);
      if (below.isEmpty) break;
      final p = below.first;
      p.jumpTo(
          (p.pixels + p.viewportDimension * 0.8).clamp(0, p.maxScrollExtent));
      await shown();
    }
    toTop();
  }

  Future<void> look(String what) async {
    // حجم كل كلام بالخط المعتاد.
    final usual = <String, double>{};
    for (final (screen, scale, name) in const [
      (_phone, 1.0, 'بالخط المعتاد'),
      (_phone, 2.0, 'بأكبر خط'),
      (_narrow, 1.0, 'والشاشة أضيق'),
      (_narrow, 2.0, 'والشاشة أضيق، بأكبر خط'),
      // كما كانت قبل أن ننظر.
      (_phone, 2.0, null),
    ]) {
      at = '$what، ${name ?? ''}';
      t.view.physicalSize = screen;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      await shown();
      if (name == null) break;
      await eachPage(() async {
        final sizes = textSizes(t);
        lost.addAll(spoiledText(t)
            .followedBy(_uneven(sizes))
            .followedBy(_untidy(t))
            .followedBy(_onTheEdge(t))
            .followedBy(_inPhonesFont(t))
            .followedBy(await outsideCards(t))
            .map((found) => '$at: $found'));
        if (screen != _phone) return;
        if (scale == 1) return usual.addAll(sizes);
        for (final MapEntry(key: text, value: size) in sizes.entries) {
          final before = usual[text] ?? 0;
          if (size < _least(text, before)) {
            lost.add('$at: صغير: «$text» ${size.toStringAsFixed(1)}، '
                'وكان ${before.toStringAsFixed(1)}');
          }
        }
      });
    }
    at = 'بعد $what';
  }

  try {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, age, day ?? DateTime(2026, 12, 6, 12),
        name: 'عبد الرحمن', // أطول من أغلب الأسماء
        shows: find.byType(HomeScreen),
        screen: _phone,
        also: also,
        first: first);
    await walk(look);
    await closeApp(t);
  } finally {
    FlutterError.onError = report;
  }
  expect(lost, isEmpty, reason: lost.join('\n'));
}
