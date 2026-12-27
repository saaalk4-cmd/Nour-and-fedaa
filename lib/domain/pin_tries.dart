/// رموز خاطئة على التوالي. رمز ولي الأمر أربعة أرقام، فبعد كل خمسة منها ينتظر من
/// يجرّب: لا يصل إليه الطفل بالتجربة، ولا يطول الأمر على من أخطأ من الأهل.
class PinTries {
  const PinTries(this.wrong, this.last);

  /// من المحفوظ على الهاتف.
  static PinTries? decode(String? saved) {
    final [wrong, last] = saved?.split(' ') ?? ['', ''];
    final at = DateTime.tryParse(last);
    return at == null ? null : PinTries(int.parse(wrong), at);
  }

  final int wrong;
  final DateTime last;

  static const inARow = 5;

  /// الساعة، وتستبدلها الاختبارات.
  static DateTime Function() now = DateTime.now;

  /// كم بقي حتى المحاولة التالية. ومن رجعت ساعة هاتفه لا ينتظر: لا يُعرف كم مضى.
  Duration get left {
    if (wrong % inARow != 0) return Duration.zero;
    final whole = Duration(minutes: wrong == inARow ? 1 : 5);
    final past = now().difference(last);
    return past.isNegative || past > whole ? Duration.zero : whole - past;
  }

  String encode() => '$wrong ${last.toUtc().toIso8601String()}';
}
