import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/text_fit.dart';
import '../../domain/lesson.dart';

/// مقاسات خطوة «اختر» على قدّ الشاشة: أكبر صورة وأوسع مسافات تظهر معها
/// الاختيارات كلها بلا تمرير. اختيار مختفٍ تحت الشاشة لا يعرف الطفل أنه موجود،
/// فيظن الظاهر كل ما هناك.
class ChooseLayout {
  const ChooseLayout(this.tight, {this.row = false});

  /// 0 = المقاس المريح، و1 = أصغر ما يبقى سهل اللمس والقراءة.
  final double tight;

  /// الاختيارات القصيرة الثلاثة في صف واحد بدل صفين.
  final bool row;

  double _at(double roomy, double small) => lerpDouble(roomy, small, tight)!;

  /// حجم الصورة أو الحرف فوق السؤال (كما في [EmojiOrText.size]).
  double get picture => _at(110, 48);

  EdgeInsets get padding =>
      EdgeInsets.fromLTRB(_at(24, 16), _at(24, 8), _at(24, 16), _at(16, 10));

  double get questionSize => _at(24, 20);

  /// بين السؤال والاختيارات، وبين الاختيارات نفسها.
  double get gap => _at(24, 12);
  double get spacing => _at(16, 10);

  /// الاختيار الطويل: صف عريض يلتفّ نصه.
  double get longHeight => _at(92, 58);
  double get longPadding => _at(12, 6);
  double get longSize => _at(22, 20);

  /// الاختيار القصير: بلاطة لكلمة أو رمز، وقد يكون تحت الرمز اسمه.
  double get shortHeight => _at(136, 96);
  double emojiSize({required bool labels}) => _at(52, labels ? 38 : 48);

  /// حجم واحد لكلام الاختيارات القصيرة كلها على بلاطات عرضها [tile]: على قدّ
  /// أعرضها، فلا تبدو كلمة أهم من أختها. والحروف وحدها كبيرة كالصور.
  double wordSize(BuildContext context, LessonStep step, double tile) {
    final words = step.options.where((o) => emojiAsset(o) == null);
    if (words.every((o) => o.runes.length <= 2)) {
      return emojiSize(labels: step.optionLabels.isNotEmpty);
    }
    final size = _at(30, 26);
    final widest = [
      for (final o in words)
        textWidth(context, o, shortStyle.copyWith(fontSize: size))
    ].reduce(max);
    return size * min(1, (tile - 2 * shortPadding) / widest);
  }

  static const shortPadding = 10.0;
  static const shortStyle = TextStyle(fontWeight: FontWeight.w700);

  static const longWidth = 300.0;
  static const _shortWidth = 130.0;

  /// إطار البلاطة من الجانبين (أو من فوق ومن تحت)، وحافتها السفلية
  /// ([Tactile.depth]).
  static const _border = 3.0;
  static const depth = 5.0;

  /// عرض ما بداخل البلاطة القصيرة، حين يكون للاختيارات كلها عرض [width].
  double shortWidth(double width) => row
      ? min(_shortWidth, ((width - 2 * spacing) / 3 - _border).floorToDouble())
      : _shortWidth;

  /// عمود الفانوس بجانب السؤال، وفوقه زر السماع.
  static const mascot = 64.0;
  static const speaker = 56.0;

  /// زر السماع لمن لا يقرؤون: كبير، وبجانب الصورة إن وُجدت.
  static const toddlerSpeaker = 88.0;

  /// لوحة «حاول مرة أخرى» التي تطلع من تحت بعد الخطأ.
  static const panel = 90.0;

  /// أوسع مقاس تظهر به الخطوة كلها في [area]، أو أصغرها إن لم يكفِ أي منها.
  /// [panel] تطلع من تحتها لوحة رد بعد الإجابة.
  static ChooseLayout fit(
    BuildContext context,
    LessonStep step,
    Size area, {
    required bool long,
    required bool textFree,
    required TextStyle? question,
    bool panel = true,
  }) {
    // نص الآية يصل من المصدر بعد فتح الخطوة، فطول بطاقتها غير معروف هنا.
    if (step.ayah > 0) return ChooseLayout(area.height < 700 ? 1 : 0.4);
    final three = !long && step.options.length == 3;
    // نترك من الأول مكان لوحة الرد إن اتسعت له الشاشة، فلا يتحرك السؤال من
    // مكانه بعد الخطأ. والحرف أو الكلمة فوق السؤال جزء منه («ذ» بلا نقطتها
    // دال)، فنصغّر له أكثر مما نصغّر لصورة.
    final letters = step.prompt != null && emojiAsset(step.prompt!) == null;
    for (final (room, tightest) in [
      if (panel) (area.height - ChooseLayout.panel, letters ? 1.0 : 0.75),
      (area.height, 1.0),
    ]) {
      for (final row in [false, if (three) true]) {
        for (var i = 0; i <= 8; i++) {
          final l = ChooseLayout(i / 8, row: row);
          if (l.tight > tightest) break;
          // قبل أن نصغّر الكل: ثلاث بلاطات في صف أرحم من بلاطتين وتحتهما واحدة.
          if (three && !row && l.tight > 0.25) break;
          if (l._height(context, step, area.width,
                  long: long, textFree: textFree, question: question) <=
              room) {
            return l;
          }
        }
      }
    }
    return ChooseLayout(1, row: three);
  }

  double _height(
    BuildContext context,
    LessonStep step,
    double screen, {
    required bool long,
    required bool textFree,
    required TextStyle? question,
  }) {
    final width = screen - padding.horizontal;
    double text(String s, TextStyle? style, double w) =>
        textHeight(context, s, style, w);

    final prompt = step.prompt;
    final top = switch (prompt) {
      null => 0.0,
      final p when emojiAsset(p) != null => picture * 1.3,
      // حرف وصورته، أو صور متجاورة: سطر واحد مهما طال ([EmojiOrText]).
      final p => text(p.characters.any(isEmoji) ? 'أ' : p,
          pictureStyle.copyWith(fontSize: picture), width),
    };
    double head;
    if (textFree) {
      final speaker = step.audio == null ? 0.0 : toddlerSpeaker;
      head = max(top, speaker);
      if (step.audio == null) {
        head += 8 + text('👨‍👩‍👧 ${step.question!}', null, width);
      }
    } else {
      final bubble = 24 +
          text(step.question!, question?.copyWith(fontSize: questionSize),
              width - mascot - 6 - 32);
      final side = mascot + (step.audio == null ? 0 : speaker);
      head = top + max(bubble, side);
    }

    final n = step.options.length;
    final labels = step.optionLabels.isNotEmpty && !textFree;
    double options;
    if (long) {
      options = spacing * (n - 1);
      for (final o in step.options) {
        final h = text(o, longStyle, longWidth - 20) +
            (labels ? 34 : 0) +
            2 * longPadding;
        options += max(h, longHeight) + _border + depth;
      }
    } else {
      final tile = shortWidth(width) + _border;
      final perRow = ((width + spacing) / (tile + spacing)).floor().clamp(1, n);
      final rows = (n / perRow).ceil();
      options = rows * (shortHeight + _border + depth) + spacing * (rows - 1);
    }
    return padding.vertical + head + gap + options;
  }

  static const pictureStyle = TextStyle(fontWeight: FontWeight.w800);

  TextStyle get longStyle =>
      TextStyle(fontSize: longSize, fontWeight: FontWeight.w700);
}
