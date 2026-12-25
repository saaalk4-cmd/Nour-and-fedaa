import 'dart:math';

import 'package:flutter/material.dart';

/// ارتفاع [text] كما سيرسمه `Text` في هذا الموضع بعرض [width]، بخط التطبيق
/// وحجم الخط الذي اختاره صاحب الجهاز (أو [scaler]: لمعرفة الارتفاع المعتاد).
/// لاختيار مقاس يتسع له المكان قبل الرسم.
double textHeight(
        BuildContext context, String text, TextStyle? style, double width,
        {TextScaler? scaler}) =>
    _measure(context, text, style, width, scaler).height;

/// عرض [text] في سطر واحد كما سيرسمه `Text` في هذا الموضع.
double textWidth(BuildContext context, String text, TextStyle? style) =>
    _measure(context, text, style, double.infinity).width;

/// الحشوة فوق الكلام وتحته في بطاقته: [least]، أو أكثر إن احتاجها تشكيل [texts].
/// فالضمة على «أُ» والتنوين تحت «ـحٍ» يخرجان عن مربع السطر، ولا يعلم بهما Flutter.
/// (المقاسات من رسم كلمات الدروس كلها بخطّي التطبيق: `test/helpers/ink.dart`.)
EdgeInsets roomForMarks(
    BuildContext context, Iterable<String> texts, TextStyle style, double least,
    {TextScaler? scaler}) {
  final (above, below) =
      _painted(context, 'ا', style, double.infinity, scaler, (p) {
    final line = p.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    return (line, p.height - line);
  });
  final all = texts.join(' ');
  // أبعد ما يصل إليه الحبر فوق السطر وتحته، بمقدار حجم الخط.
  final (up, down) = style.fontFamily == 'AmiriQuran'
      ? (
          all.contains(_pauses) ? 1.82 : 1.44,
          all.contains(_lowest) ? 0.97 : 0.8
        )
      : (
          all.contains(_highMarks)
              ? 1.32
              : all.contains(_marksAbove)
                  ? 1.2
                  : 1.0,
          all.contains(_marksBelow) ? 0.7 : 0.48
        );
  final size =
      (scaler ?? MediaQuery.textScalerOf(context)).scale(style.fontSize!);
  // ويبقى بينه وبين الحافة هذا القدر.
  const free = 2.0;
  return EdgeInsets.only(
      top: max(least, up * size - above + free),
      bottom: max(least, down * size - below + free));
}

/// علامات الوقف في المصحف: فوق كل ما في السطر. وميمه الصغيرة تحت الحرف، ومعها
/// تنوين الكسر: أنزل ما فيه.
final _pauses = RegExp('[\u06D6-\u06DC]');
final _lowest = RegExp('[\u064D\u06ED]');
final _marksAbove = RegExp('[\u064B\u064C\u064E\u064F\u0651\u0652]');
final _marksBelow = RegExp('[\u064D\u0650]');

/// علامة فوق همزة، أو فوق شدة.
final _highMarks = RegExp('[أآؤئ\u0651][\u064B\u064C\u064E\u064F\u0651\u0652]'
    '|[\u064B\u064C\u064E\u064F]\u0651');

/// كم كبر الكلام العادي على هذا الهاتف: 1 كما هو، و2 ضعفه. لما يكبر معه.
double textGrowth(BuildContext context) {
  const plain = 14.0;
  return MediaQuery.textScalerOf(context).scale(plain) / plain;
}

/// ارتفاع شريط علوي فيه سطران: يعلو مع الخط الكبير بقدر ما يكبر العنوان فيه.
/// (الشريط لا يحدّ طول عنوانه، بل يقصّ ما زاد: أول ما يضيع همزة «أ» من فوق.)
double twoLineBar(BuildContext context) =>
    kToolbarHeight * textGrowth(context).clamp(1, 1.34);

/// عرض أعرض كلمة في [texts]. وإن ضاق عنها السطر انكسرت من وسطها.
double widestWord(
        BuildContext context, Iterable<String> texts, TextStyle? style) =>
    texts
        .expand((text) => text.split(RegExp(r'\s+')))
        .map((word) => textWidth(context, word, style))
        .reduce(max);

/// الكلمة التي يسعها مكانها بهذا القدر ([roomFor]) تصغر قليلًا ولا يتغيّر
/// موضعها. ودونه لها موضع أوسع.
const nearFull = 0.8;

/// حجم خط واحد يظهر به كل من [texts] كاملًا في سطر عرضه [width]: حجم [style]،
/// أو أصغر منه على قدّ أعرضها، فلا تبدو كلمة أهم من أختها.
double sizeToFit(BuildContext context, Iterable<String> texts, TextStyle style,
        double width) =>
    _shrunk(context, style.fontSize!, roomFor(context, texts, style, width));

/// شكل الاسم [name] على بلاطة داخلها بعرض [width]: في سطر واحد ولو صغر قليلًا.
/// فإن صغر كثيرًا (اسم من كلمات والخط كبير) ففي سطرين، ولا تنكسر فيه كلمة.
TextStyle nameStyle(
    BuildContext context, String name, TextStyle style, double width) {
  final size = style.fontSize!;
  final one = roomFor(context, [name], style, width);
  final words = name.split(' ');
  if (one >= nearFull || words.length == 1) {
    return style.copyWith(fontSize: _shrunk(context, size, one));
  }
  // أحسن موضع ينقسم عنده الاسم سطرين.
  final two = [
    for (var i = 1; i < words.length; i++)
      roomFor(context, [words.take(i).join(' '), words.skip(i).join(' ')],
          style, width),
  ].reduce(max);
  return style.copyWith(fontSize: _shrunk(context, size, two), height: 1.3);
}

/// [style] بأكبر حجم، لا يزيد على حجمه، يظهر به [text] كاملًا داخل [box] في سطر
/// أو أكثر، ولا تنكسر فيه كلمة.
TextStyle styleToFill(
    BuildContext context, String text, TextStyle style, BoxConstraints box) {
  for (var size = style.fontSize!; size > 8; size--) {
    final sized = style.copyWith(fontSize: size);
    if (widestWord(context, [text], sized) <= box.maxWidth &&
        textHeight(context, text, sized, box.maxWidth) <= box.maxHeight) {
      return sized;
    }
  }
  return style.copyWith(fontSize: 8);
}

/// ما يتسع له سطر عرضه [width] من عرض أعرض [texts]: 1 أو أكثر إن وسعه كله.
double roomFor(BuildContext context, Iterable<String> texts, TextStyle style,
        double width) =>
    width / texts.map((t) => textWidth(context, t, style)).reduce(max);

/// حجم الخط الذي يظهر على الشاشة بمقدار [part] مما يظهر به [size]، ولا يزيد
/// عليه.
double _shrunk(BuildContext context, double size, double part) {
  if (part >= 1) return size;
  // نبحث عنه ولا نقسم: العنوان لا يكبر بنسبة الكلام الصغير (`AppTextScaler`).
  final scaler = MediaQuery.textScalerOf(context);
  // وننقصه شعرة: عرض الكلمة لا يتبع حجمها بالضبط، ولو زاد على السطر لانكسرت.
  final shown = scaler.scale(size) * part * 0.998;
  var fits = 0.0;
  var tooBig = size;
  for (var i = 0; i < 40; i++) {
    final half = (fits + tooBig) / 2;
    scaler.scale(half) > shown ? tooBig = half : fits = half;
  }
  return fits;
}

Size _measure(BuildContext context, String text, TextStyle? style, double width,
        [TextScaler? scaler]) =>
    _painted(context, text, style, width, scaler, (p) => p.size);

/// ما يقرؤه [read] من [text] بعد أن يُرتّب كما سيرتّبه `Text` في هذا الموضع.
T _painted<T>(BuildContext context, String text, TextStyle? style, double width,
    TextScaler? scaler, T Function(TextPainter) read) {
  final plain = DefaultTextStyle.of(context);
  final p = TextPainter(
    text: TextSpan(text: text, style: plain.style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: scaler ?? MediaQuery.textScalerOf(context),
    textHeightBehavior: plain.textHeightBehavior,
  )..layout(maxWidth: width);
  final out = read(p);
  p.dispose();
  return out;
}
