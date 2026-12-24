import 'dart:convert';

import 'story.dart';

/// القصص التي أتمّها الطفل (وصل لصفحة النهاية)، الأحدث آخرًا.
/// تُحفظ على الجهاز فقط، وتُحذف مع الطفل.
class StoryShelf {
  const StoryShelf([this.done = const []]);

  final List<String> done;

  static String key(int childId) => 'stories_$childId';

  bool has(String id) => done.contains(id);

  /// يضيف القصة لآخر القائمة (أو ينقلها إليه إن قرأها من قبل).
  StoryShelf add(String id) => StoryShelf([
        for (final d in done)
          if (d != id) d,
        id,
      ]);

  /// القصة التالية للطفل بعد [id]: أول قصة لم يُتمّها بعدها على الرفّ [onShelf]
  /// (وبعد آخره نرجع لأوله)، أو null إن أتمّها كلها.
  Story? nextAfter(String id, List<Story> onShelf) {
    final at = onShelf.indexWhere((s) => s.id == id);
    for (var i = 1; i <= onShelf.length; i++) {
      final s = onShelf[(at + i) % onShelf.length];
      if (s.id != id && !has(s.id)) return s;
    }
    return null;
  }

  String encode() => jsonEncode({'v': 1, 'done': done});

  static StoryShelf decode(String? raw) {
    if (raw == null) return const StoryShelf();
    try {
      final j = jsonDecode(raw);
      final d = j is Map ? j['done'] : null;
      if (d is! List) return const StoryShelf();
      return StoryShelf({
        for (final x in d)
          if (x is String && x.isNotEmpty) x,
      }.toList());
    } catch (_) {
      return const StoryShelf();
    }
  }
}
