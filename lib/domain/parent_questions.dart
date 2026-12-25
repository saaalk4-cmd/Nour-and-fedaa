import 'dart:convert';

import 'arabic_count.dart';

/// سؤال كتبه المراهق لولي أمره، وما وصله عليه.
class ParentQuestion {
  const ParentQuestion({
    required this.text,
    required this.askedAt,
    this.reply,
    this.talked = false,
    this.seen = false,
  });

  final String text;
  final DateTime askedAt;

  /// ما كتبه ولي الأمر (null: لم يكتب).
  final String? reply;

  /// تكلّما عنه بدل الكتابة.
  final bool talked;

  /// رأى المراهق الرد.
  final bool seen;

  bool get waiting => reply == null && !talked;

  ParentQuestion _with({String? reply, bool? talked, bool? seen}) =>
      ParentQuestion(
        text: text,
        askedAt: askedAt,
        reply: reply ?? this.reply,
        talked: talked ?? this.talked,
        seen: seen ?? this.seen,
      );

  Map<String, Object?> _toJson() => {
        'q': text,
        'at': askedAt.toIso8601String(),
        if (reply != null) 'a': reply,
        if (talked) 'talked': true,
        if (seen) 'seen': true,
      };

  static ParentQuestion? _fromJson(Object? o) {
    if (o is! Map) return null;
    final text = '${o['q'] ?? ''}'.trim();
    final at = DateTime.tryParse('${o['at']}');
    if (text.isEmpty || at == null) return null;
    return ParentQuestion(
      text: text,
      askedAt: at,
      reply: o['a'] as String?,
      talked: o['talked'] == true,
      seen: o['seen'] == true,
    );
  }
}

/// «اسأل ولي أمرك»: أسئلة المراهق، الأحدث أولًا. يكتب في رئيسيته، ويرد ولي أمره من
/// لوحته على الهاتف نفسه. لا تُرفع إلى أي مكان، وتُحذف مع الطفل.
class QuestionBox {
  const QuestionBox(this.all);

  final List<ParentQuestion> all;

  static String key(int childId) => 'ask_$childId';

  static const maxQuestions = 50;
  static const maxQuestion = 300;
  static const maxReply = 600;

  /// ما لم يصله رد.
  int get waiting => all.where((q) => q.waiting).length;

  /// ردود لم يرها المراهق بعد.
  int get news => all.where((q) => !q.waiting && !q.seen).length;

  /// سطر البطاقة في رئيسية المراهقين.
  String get line => switch ((news, waiting)) {
        (0, 0) => 'اكتب سؤالك، ويصلك الرد هنا',
        (0, final n) => counted(n, 'سؤال واحد ينتظر الرد',
            'سؤالان ينتظران الرد', 'أسئلة تنتظر الرد', 'سؤالًا تنتظر الرد'),
        (1, _) => 'وصلك رد جديد',
        (2, _) => 'وصلك ردّان جديدان',
        (final n, _) =>
          'وصلتك ${counted(n, '', '', 'ردود جديدة', 'ردًّا جديدًا')}',
      };

  /// ما تقوله لوحة ولي الأمر.
  String get forParent => waiting == 0
      ? 'لا سؤال ينتظر ردك الآن'
      : counted(waiting, 'سؤال واحد ينتظر ردك', 'سؤالان ينتظران ردك',
          'أسئلة تنتظر ردك', 'سؤالًا تنتظر ردك');

  static String _cut(String s, int max) {
    final t = s.trim();
    return t.length > max ? t.substring(0, max) : t;
  }

  QuestionBox ask(String text, DateTime at) {
    final q = _cut(text, maxQuestion);
    if (q.isEmpty) return this;
    return QuestionBox([ParentQuestion(text: q, askedAt: at), ...all]
        .take(maxQuestions)
        .toList());
  }

  QuestionBox _change(int i, ParentQuestion q) =>
      QuestionBox([...all]..[i] = q);

  /// يكتب الرد، أو يصحّحه.
  QuestionBox reply(int i, String text) {
    final a = _cut(text, maxReply);
    if (a.isEmpty) return this;
    return _change(i, all[i]._with(reply: a, seen: false));
  }

  QuestionBox talkedAbout(int i) =>
      _change(i, all[i]._with(talked: true, seen: false));

  QuestionBox removeAt(int i) => QuestionBox([...all]..removeAt(i));

  /// فتح المراهق صفحته ورأى ما وصله.
  QuestionBox seen() => QuestionBox([
        for (final q in all) q.waiting ? q : q._with(seen: true),
      ]);

  String encode() => jsonEncode([for (final q in all) q._toJson()]);

  static QuestionBox decode(String? raw) {
    if (raw == null) return const QuestionBox([]);
    try {
      return QuestionBox([
        for (final o in jsonDecode(raw) as List)
          if (ParentQuestion._fromJson(o) case final q?) q,
      ]);
    } catch (_) {
      return const QuestionBox([]);
    }
  }
}
