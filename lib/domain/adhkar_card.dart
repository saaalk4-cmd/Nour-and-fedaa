import 'hadith.dart';
import 'lesson.dart';

/// بطاقة ذكر: كلام النبي ﷺ كما ورد بين «» في متن حديث معتمد، بلا أي نص مضاف.
class AdhkarCard {
  const AdhkarCard({
    required this.lessonId,
    required this.title,
    required this.icon,
    required this.phrases,
    required this.fromNarrator,
    required this.reference,
    this.audio,
  });

  final String lessonId;
  final String title;
  final String? icon;
  final List<String> phrases;
  final String fromNarrator;
  final String reference;

  /// ملف صوت للذكر إن وُجد (assets/audio/adhkar/<hadith>.mp3) بعد مراجعته.
  final String? audio;

  static String audioPathFor(String hadithId) =>
      'assets/audio/adhkar/$hadithId.mp3';

  /// العبارات المقتبسة بين «» في المتن، حرفيًا.
  static List<String> quotedPhrases(String matn) => [
        for (final m in RegExp('«([^»]+)»').allMatches(matn))
          m.group(1)!.trim(),
      ];

  /// تُبنى البطاقات من دروس معتمدة شرعيًا فقط، وحديث واحد لكل بطاقة بلا تكرار.
  static List<AdhkarCard> build(
    List<Lesson> lessons,
    Map<String, Hadith> hadiths, {
    Set<String> audioAssets = const {},
  }) {
    final seen = <String>{};
    final out = <AdhkarCard>[];
    for (final l in lessons) {
      if (!l.contentVerified) continue;
      for (final s in l.steps) {
        final id = s.hadith;
        if (s.type != StepType.hadith || id == null || !seen.add(id)) continue;
        final h = hadiths[id];
        if (h == null) continue;
        final phrases = quotedPhrases(h.matn);
        if (phrases.isEmpty) continue;
        final audio = audioPathFor(id);
        out.add(AdhkarCard(
          lessonId: l.id,
          title: l.title,
          icon: l.icon,
          phrases: phrases,
          fromNarrator: h.fromNarrator,
          reference: h.reference,
          audio: audioAssets.contains(audio) ? audio : null,
        ));
      }
    }
    return out;
  }
}
