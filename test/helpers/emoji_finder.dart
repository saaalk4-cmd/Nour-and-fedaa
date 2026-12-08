import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:flutter_test/flutter_test.dart';

/// الإيموجي بقى صورة 3D (EmojiOrText)، فـ find.text مبيلاقيهوش.
Finder findEmoji(String e) =>
    find.byWidgetPredicate((w) => w is EmojiOrText && w.text == e);
