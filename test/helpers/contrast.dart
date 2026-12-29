/// هل تُرى كل كلمة على ما خلفها؟ نقيس ما رُسم فعلًا: لون الحبر، وما تحته من صورة
/// أو تدرّج أو سحابة.
library;

import 'dart:math';

import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'whole_app.dart';

/// كلمة أو أيقونة على الشاشة، وتباينها مع ما خلفها: من 1 (لا تُرى) إلى 21.
typedef Seen = ({
  String word,
  double contrast,
  double size,
  FontWeight weight,
  bool icon,

  /// في زر معطّل: يبهت عمدًا.
  bool off,
  Offset at,
  Color ink,
  Color behind,
});

/// الحد نفسه الذي في دليل فلاتر وأداة أندرويد لفحص الوضوح: 4.5 للكلام الصغير،
/// و3 للكبير والعريض والأيقونات.
double leastContrast(Seen s) => s.icon ||
        s.size >= 17.99 ||
        s.size >= 13.99 && s.weight.value >= FontWeight.w700.value
    ? 3
    : 4.5;

/// أيقونات النظام بخطها، فتُقاس مثل الكلام (في الاختبارات مربعات فارغة).
Future<void> loadIconFont() async {
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

/// عدد نقاط الصورة لكل نقطة على الشاشة: بها يظهر لون الحرف الرفيع كما هو.
const _ratio = 2.0;

/// الكلام نفسه بلون واحد.
InlineSpan _painted(InlineSpan span, Color color) => span is! TextSpan
    ? span
    : TextSpan(
        text: span.text,
        style: (span.style ?? const TextStyle())
            .copyWith(color: color, decorationColor: color),
        children: [
          for (final s in span.children ?? const <InlineSpan>[])
            _painted(s, color)
        ],
        recognizer: span.recognizer,
        mouseCursor: span.mouseCursor,
        semanticsLabel: span.semanticsLabel,
        locale: span.locale,
        spellOut: span.spellOut,
      );

/// صورة الشاشة، نقطة نقطة.
class Photo {
  Photo(this._bytes, this.width, this.height);
  final ByteData _bytes;
  final int width;
  final int height;

  int channel(int dot, int c) => _bytes.getUint8(dot * 4 + c);
  Color operator [](int dot) =>
      Color.fromARGB(255, channel(dot, 0), channel(dot, 1), channel(dot, 2));

  int far(Photo other, int dot) => [
        for (var c = 0; c < 3; c++)
          (channel(dot, c) - other.channel(dot, c)).abs()
      ].reduce((a, b) => a + b);
}

/// ما على الشاشة الآن.
Future<Photo> photo(WidgetTester t) async {
  final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
  return (await t.runAsync(() async {
    final image = await layer.toImage(Offset.zero & t.view.physicalSize,
        pixelRatio: _ratio);
    final bytes = await image.toByteData();
    final photo = Photo(bytes!, image.width, image.height);
    image.dispose();
    return photo;
  }))!;
}

String _hex(Color c) =>
    c.toARGB32().toRadixString(16).substring(2).toUpperCase();

/// تحت نافذة مفتوحة: يُظلَّل عمدًا.
bool _under(Element words) {
  BuildContext? at = words;
  while (at != null) {
    final page = ModalRoute.of(at);
    if (page == null) return false;
    if (!page.isCurrent) return true;
    at = page.navigator?.context;
  }
  return false;
}

/// كم أبهته ما حوله (Opacity)، وهل هو في زر معطّل: من أزرار فلاتر، أو من أزرارنا
/// التي تبهت حين لا تُلمس.
({bool off, double fade}) _faded(Element words) {
  var off = false, still = false, fade = 1.0;
  words.visitAncestorElements((e) {
    final w = e.widget;
    off |= w is ButtonStyleButton && !w.enabled;
    still |= w is Tactile && w.onTap == null;
    final left = switch (w) {
      Opacity(:final opacity) => opacity,
      FadeTransition(:final opacity) => opacity.value,
      _ => 1.0,
    };
    if (left < 1) {
      fade *= left;
      // الزر نفسه، أو اسمه المكتوب تحته.
      off |= still || _stillButton(e);
    }
    return true;
  });
  return (off: off, fade: fade);
}

bool _stillButton(Element faded) {
  var still = false;
  void look(Element e) {
    still |= e.widget is Tactile && (e.widget as Tactile).onTap == null;
    if (!still) e.visitChildren(look);
  }

  faded.visitChildren(look);
  return still;
}

/// التباين بين لونين: من 1 (لون واحد) إلى 21 (أسود على أبيض).
double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

/// كل كلمة وأيقونة ظاهرة الآن.
Future<List<Seen>> seenWords(WidgetTester t) async {
  final all = [
    for (final e in find.byType(RichText).evaluate())
      (e, e.renderObject! as RenderParagraph)
  ];
  final own = [for (final (_, p) in all) p.text];
  Future<Photo> painted(Color color) async {
    for (final (i, (_, p)) in all.indexed) {
      p.text = _painted(own[i], color);
    }
    await t.pump();
    return photo(t);
  }

  final now = await photo(t);
  // بلا كلام: ما خلفه وحده. ثم كله بلون واحد: أين يقع حبره، ولو كان بلون ما خلفه.
  final behind = await painted(const Color(0x00000000));
  const mark = Color(0xFFFF00FF);
  final marked = await painted(mark);
  for (final (i, (_, p)) in all.indexed) {
    p.text = own[i];
  }
  await t.pump();

  final seen = <Seen>[];
  for (final (e, p) in all) {
    final style = p.text.style;
    final icon = style?.fontFamily?.contains('MaterialIcons') ?? false;
    final where = p.getTransformTo(null);
    if (_under(e)) continue;
    final (:off, :fade) = _faded(e);
    final words = p.text.toPlainText();
    for (final m in RegExp(r'[^\s\uFFFC]+').allMatches(words)) {
      final boxes = [
        for (final box in p.getBoxesForSelection(
            TextSelection(baseOffset: m.start, extentOffset: m.end)))
          MatrixUtils.transformRect(where, box.toRect())
      ];
      // (كم غطّى الحبر النقطة، والنقطة)
      final dots = <(double, int)>[];
      for (final r in boxes) {
        for (var y = max(0, (r.top * _ratio).floor());
            y < min(now.height, (r.bottom * _ratio).ceil());
            y++) {
          for (var x = max(0, (r.left * _ratio).floor());
              x < min(now.width, (r.right * _ratio).ceil());
              x++) {
            final dot = y * now.width + x;
            final change = marked.far(behind, dot);
            if (change <= 12) continue;
            final whole = (255 - behind.channel(dot, 0)) +
                behind.channel(dot, 1) +
                (255 - behind.channel(dot, 2));
            if (whole >= 60) dots.add((change / whole, dot));
          }
        }
      }
      if (dots.isEmpty) continue;
      // قلب الحرف، لا حافته المبتلعة في ما حولها. وما لا يظهر قلبه كاملًا مقطوع
      // عند حافة الشاشة، أو يمرّ تحت شريطها، أو لم يكتمل ظهوره بعد.
      final most = dots.map((d) => d.$1).reduce(max);
      if (most < 0.93 * fade) continue;
      final core = [
        for (final (cover, dot) in dots)
          if (cover >= most * 0.9) (contrast(now[dot], behind[dot]), dot)
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final (clear, dot) = core[core.length ~/ 2];
      seen.add((
        word: icon ? 'أيقونة ${words.runes.first.toRadixString(16)}' : m[0]!,
        contrast: clear,
        size: p.textScaler.scale(style?.fontSize ?? 14) *
            where.getMaxScaleOnAxis(),
        weight: style?.fontWeight ?? FontWeight.w400,
        icon: icon,
        off: off,
        at: boxes.first.center,
        ink: now[dot],
        behind: behind[dot],
      ));
    }
  }
  return seen;
}

/// أشرطة التقدّم وحلقاته الظاهرة الآن: ما لا يُعرف مليانه من فارغه، فالفارغ منها كأنه
/// مليان.
Future<List<String>> dullBars(WidgetTester t, String at) async {
  final bars = <(Element, Color, Color, double)>[
    for (final e in find.byType(GlossyBar).evaluate())
      if (e.widget case GlossyBar(:final color, :final track))
        (e, color, track, 0),
    for (final e in find.byType(CircularProgressIndicator).evaluate())
      if (e.widget
          case CircularProgressIndicator(
            value: _?,
            :final color?,
            :final backgroundColor?,
            :final strokeWidth?,
          ))
        // نصف خط الحلقة خارج مربعها.
        (e, color, backgroundColor, strokeWidth / 2),
  ];
  if (bars.isEmpty) return const [];
  final page = await photo(t);
  final screen = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  final dull = <String>[];
  for (final (bar, full, track, outside) in bars) {
    final it = find.byElementPredicate((e) => e == bar);
    // ما يغطيه شريط التبويب أو نافذة لا يُرى.
    if (_under(bar) || it.hitTestable().evaluate().isEmpty) continue;
    // نقطة فوقه: البطاقة التي هو عليها، ومجراه شفاف فوقها.
    final above = t.getRect(it).topCenter - Offset(0, outside + 3);
    if (!screen.contains(above)) continue;
    final card = page[
        (above.dy * _ratio).floor() * page.width + (above.dx * _ratio).floor()];
    final empty = Color.alphaBlend(track, card);
    final clear = contrast(full, empty);
    if (clear < 3) {
      dull.add('$at: شريط ${clear.toStringAsFixed(2)} من 3 '
          '(${_hex(full)} على ${_hex(empty)})');
    }
  }
  return dull;
}

/// ما لا يُرى جيدًا في الشاشة المفتوحة، أو النافذة التي فوقها، من أولها إلى آخرها.
/// و[at] اسمها في التقرير.
Future<Set<String>> faintWords(WidgetTester t, String at) async {
  final faint = <String>{};
  Future<void> look() async {
    for (final s in await seenWords(t)) {
      final least = leastContrast(s);
      if (s.off || s.contrast >= least) continue;
      faint.add('$at: «${s.word}» ${s.contrast.toStringAsFixed(2)} من $least '
          '(${_hex(s.ink)} على ${_hex(s.behind)})');
    }
  }

  await look();
  faint.addAll(await dullBars(t, at));
  final lists = [
    for (final s in t.stateList<ScrollableState>(find.byType(Scrollable)))
      if (ModalRoute.of(s.context)?.isCurrent ?? true)
        if (s.position case final p
            when p.axis == Axis.vertical &&
                p.hasContentDimensions &&
                p.maxScrollExtent > 0)
          p,
  ]..sort((a, b) => b.viewportDimension.compareTo(a.viewportDimension));
  if (lists.isEmpty) return faint;
  final list = lists.first;
  // نصف الشاشة كل مرة: ما كان عند حافتها يُرى كله في المرة التالية. والقائمة
  // الطويلة جدًا (سجل المصادر) تتشابه بطاقاتها: عشر نظرات منها تكفي.
  final step = max(list.viewportDimension / 2, list.maxScrollExtent / 10);
  while (list.pixels < list.maxScrollExtent) {
    list.jumpTo(min(list.pixels + step, list.maxScrollExtent));
    await t.pump(const Duration(milliseconds: 300));
    await look();
    faint.addAll(await dullBars(t, at));
  }
  list.jumpTo(0);
  await t.pump(const Duration(milliseconds: 300));
  return faint;
}

/// يفتح التطبيق لطفل عمره [age] في الساعة [hour]، ويمشي فيه [walk]. وكل كلمة وأيقونة
/// في كل ما ينظر إليه تُرى على ما خلفها.
Future<void> staysClear(
    WidgetTester t, int age, int hour, Future<void> Function(Look look) walk,
    {Future<void> Function()? first}) async {
  final faint = <String>{};
  await openApp(t, age, DateTime(2026, 12, 6, hour),
      name: 'يوسف',
      screen: const Size(360, 760),
      shows: find.byType(HomeScreen),
      first: first);
  await walk((at) async => faint.addAll(await faintWords(t, at)));
  // قبل التأكد: قاعدة تبقى مفتوحة توقف الاختبار الذي بعده.
  await closeApp(t);
  expect(faint, isEmpty, reason: faint.join('\n'));
}
