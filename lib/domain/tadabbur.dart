import 'dart:convert';

/// أسئلة التدبّر: أسئلة تأمّل عامة، لا نص ديني فيها.
const tadabburQuestions = [
  'ماذا فهمت من السورة؟',
  'ما الذي ستعمل به اليوم؟',
];

/// خاطرة واحدة في «دفتر تدبّر»: خاصة بالمراهق ومحفوظة على جهازه فقط.
class TadabburEntry {
  const TadabburEntry({
    required this.surah,
    required this.surahTitle,
    required this.date,
    required this.understood,
    required this.act,
  });

  final int surah;
  final String surahTitle;
  final DateTime date;
  final String understood;
  final String act;

  bool get isEmpty => understood.trim().isEmpty && act.trim().isEmpty;

  Map<String, Object?> toJson() => {
        'surah': surah,
        'title': surahTitle,
        'date': date.toIso8601String(),
        'understood': understood,
        'act': act,
      };

  static TadabburEntry? fromJson(Object? o) {
    if (o is! Map) return null;
    final date = DateTime.tryParse('${o['date']}');
    final surah = o['surah'];
    if (date == null || surah is! int) return null;
    return TadabburEntry(
      surah: surah,
      surahTitle: '${o['title'] ?? ''}',
      date: date,
      understood: '${o['understood'] ?? ''}',
      act: '${o['act'] ?? ''}',
    );
  }
}

/// الدفتر كله: الأحدث أولًا.
class TadabburNotebook {
  const TadabburNotebook(this.entries);

  final List<TadabburEntry> entries;

  /// حدّ معقول لحجم الدفتر على الجهاز.
  static const maxEntries = 500;
  static const maxChars = 2000;

  TadabburNotebook add(TadabburEntry e) {
    if (e.isEmpty) return this;
    String cut(String s) =>
        s.length > maxChars ? s.substring(0, maxChars) : s.trim();
    final clean = TadabburEntry(
      surah: e.surah,
      surahTitle: e.surahTitle,
      date: e.date,
      understood: cut(e.understood),
      act: cut(e.act),
    );
    return TadabburNotebook([clean, ...entries].take(maxEntries).toList());
  }

  TadabburNotebook removeAt(int i) =>
      TadabburNotebook([...entries]..removeAt(i));

  String encode() => jsonEncode([for (final e in entries) e.toJson()]);

  static TadabburNotebook decode(String? raw) {
    if (raw == null) return const TadabburNotebook([]);
    try {
      final list = jsonDecode(raw) as List;
      return TadabburNotebook([
        for (final o in list)
          if (TadabburEntry.fromJson(o) case final e?) e,
      ]);
    } catch (_) {
      return const TadabburNotebook([]);
    }
  }
}
