import 'dart:convert';

/// أين توقف الطفل اليوم في ما لم يكمله: خطوة الدرس، أو آية السورة، أو صفحة القصة.
/// فمن خرج منه (سحبة بالخطأ، أو مكالمة، أو أغلق الهاتف التطبيق) يكمل من مكانه. ويبدأ
/// كل يوم من الأول: من نسي ما سمعه أمس يسمعه من جديد.
class Halfway {
  const Halfway(this.day, [this._at = const {}]);

  final DateTime day;
  final Map<String, Stop> _at;

  static String key(int childId) => 'halfway_$childId';

  /// اسم الدرس هنا، ومراجعته غيره.
  static String lesson(String id, {bool review = false}) =>
      review ? 'review/$id' : 'lesson/$id';
  static String story(String id) => 'story/$id';

  Stop? of(String what) => _at[what];

  /// توقف في [what] عند [stop]، أو أكمله (null).
  Halfway put(String what, Stop? stop) => Halfway(day, {
        for (final MapEntry(:key, :value) in _at.entries)
          if (key != what) key: value,
        if (stop != null) what: stop,
      });

  static String _date(DateTime d) => d.toIso8601String().substring(0, 10);

  String encode() => jsonEncode({
        'd': _date(day),
        'at': {
          for (final MapEntry(:key, :value) in _at.entries)
            key: {
              's': value.step,
              if (value.mistakes > 0) 'm': value.mistakes,
              if (value.ayah > 0) 'a': value.ayah,
              if (value.done) 'x': 1,
            },
        },
      });

  /// ما حُفظ في يوم غير يوم [now] يُنسى، وما لا يُقرأ كأنه لم يكن.
  static Halfway decode(String? raw, DateTime now) {
    final empty = Halfway(now);
    try {
      final j = jsonDecode(raw ?? '{}');
      if (j case {'d': final String day, 'at': final Map<String, dynamic> at}
          when day == _date(now)) {
        return Halfway(now, {
          for (final MapEntry(:key, :value) in at.entries)
            if (value case {'s': final int step} when step >= 0)
              key: Stop(step,
                  mistakes: _count(value['m']),
                  ayah: _count(value['a']),
                  done: value['x'] == 1),
        });
      }
    } on FormatException {/* كأنه لم يكن */}
    return empty;
  }

  static int _count(Object? n) => n is int && n > 0 ? n : 0;
}

/// موضع توقف: [step] الخطوة أو الصفحة (من الصفر)، و[mistakes] ما أخطأ فيه قبلها.
class Stop {
  const Stop(this.step, {this.mistakes = 0, this.ayah = 0, this.done = false});

  final int step;
  final int mistakes;

  /// الآية التي وصل إليها القارئ في خطوة السورة.
  final int ayah;

  /// أتمّ الخطوة نفسها، ولم ينتقل بعدها.
  final bool done;
}
