import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/features/coloring/coloring_screens.dart';
import 'package:buraq/features/hifz/lantern.dart';
import 'package:flutter/material.dart';

/// ما يراه الطفل من [w]: كلام بلونه، وصورة، وما يُرسم بقدر.
String? shown(Widget w) => switch (w) {
      RichText(:final text) =>
        '${text.toPlainText()} ${text.style?.color?.toARGB32().toRadixString(16)}',
      Image(:final image) => '$image',
      GlossyBar(:final value) => 'شريط $value',
      ProgressIndicator(:final value?) => 'مؤشر $value',
      Switch(:final value) => 'مفتاح $value',
      SurahLantern(:final glow) => 'فانوس نوره $glow',
      FillLayer(:final fills) => 'رسمة ألوانها $fills',
      _ => null,
    };
