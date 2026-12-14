/// ما أوقفه فريق براق مؤقتًا من المحتوى لكل المستخدمين (مثلًا لتصحيح خطأ
/// بلّغ عنه ولي أمر)، من غير تحديث للتطبيق.
///
/// يصل من وثيقة `content/flags` في Firestore، بالشكل:
/// `{lessons_off: [...], stories_off: [...], sections_off: [...],
/// occasions_off: [...]}`،
/// ويُحفظ على الهاتف فيبقى ساريًا بلا إنترنت. حذف الوثيقة يعيد كل شيء.
class ContentPause {
  const ContentPause({
    this.lessons = const {},
    this.stories = const {},
    this.sections = const {},
    this.occasions = const {},
  });

  static const none = ContentPause();

  final Set<String> lessons;
  final Set<String> stories;
  final Set<String> sections;
  final Set<String> occasions;

  bool get isEmpty =>
      lessons.isEmpty &&
      stories.isEmpty &&
      sections.isEmpty &&
      occasions.isEmpty;

  /// بصمة ثابتة للمقارنة: نفس المحتوى الموقوف = نفس البصمة.
  String get key => [
        for (final s in [lessons, stories, sections, occasions])
          (s.toList()..sort()).join(',')
      ].join('|');

  /// يتجاهل أي قيمة غير نص، فوثيقة مكتوبة غلط لا توقف التطبيق.
  factory ContentPause.fromJson(Map<String, dynamic>? j) {
    Set<String> ids(String k) {
      final v = j?[k];
      if (v is! List) return const {};
      return {
        for (final x in v)
          if (x is String && x.trim().isNotEmpty) x.trim()
      };
    }

    return ContentPause(
      lessons: ids('lessons_off'),
      stories: ids('stories_off'),
      sections: ids('sections_off'),
      occasions: ids('occasions_off'),
    );
  }

  Map<String, dynamic> toJson() => {
        'lessons_off': lessons.toList()..sort(),
        'stories_off': stories.toList()..sort(),
        'sections_off': sections.toList()..sort(),
        'occasions_off': occasions.toList()..sort(),
      };
}
