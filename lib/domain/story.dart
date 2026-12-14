import 'dart:convert';

import 'age_band.dart';

/// كلمات النص كما يقرؤها الراوي: كل ما بين المسافات كلمة.
List<String> readAlongWords(String text) => text.trim().split(RegExp(r'\s+'));

/// الكلمة التي ينطقها الراوي عند [ms] من بداية المقطع (-1 قبل أول كلمة).
int wordAt(List<int> marks, int ms) {
  var i = -1;
  while (i + 1 < marks.length && marks[i + 1] <= ms) {
    i++;
  }
  return i;
}

/// توقيت بداية كل كلمة من [text] في صوت الراوي (بالمللي ثانية).
List<int>? _marks(Object? raw, {String? audio, String? text}) {
  if (raw == null) return null;
  final marks = [for (final m in raw as List<dynamic>) m as int];
  if (audio == null || text == null) {
    throw const FormatException('توقيت كلمات بلا صوت أو بلا نص');
  }
  if (marks.length != readAlongWords(text).length) {
    throw const FormatException('عدد التوقيتات لا يطابق كلمات النص');
  }
  for (var i = 1; i < marks.length; i++) {
    if (marks[i] < marks[i - 1]) {
      throw const FormatException('توقيت الكلمات غير مرتّب');
    }
  }
  return marks;
}

/// آيات تُعرض في المشهد بالمرجع فقط؛ النص يُجلب من مصدر القرآن المرخّص.
class AyahRef {
  const AyahRef(this.surah, this.from, this.to);

  final int surah;
  final int from;
  final int to;

  factory AyahRef.fromJson(Map<String, dynamic> j) {
    final surah = j['surah'] as int? ?? 0;
    final from = j['from'] as int? ?? 0;
    final to = j['to'] as int? ?? from;
    if (surah < 1 || surah > 114 || from < 1 || to < from) {
      throw const FormatException('مرجع آية غير صحيح');
    }
    return AyahRef(surah, from, to);
  }
}

/// مشهد من القصة: رسمة، وجملة سرد قصيرة، وآيات اختيارية.
class StoryScene {
  const StoryScene({
    required this.emoji,
    this.image,
    this.narration,
    this.ayah,
    this.audio,
    this.audioMarks,
  });

  final String emoji;
  final String? image;
  final String? narration;
  final AyahRef? ayah;
  final String? audio;

  /// بداية كل كلمة من السرد في [audio]، لتلوين الكلمة التي يقرؤها الراوي.
  final List<int>? audioMarks;

  factory StoryScene.fromJson(Map<String, dynamic> j) {
    final narration = (j['narration'] as String?)?.trim();
    final ayah = j['ayah'] == null
        ? null
        : AyahRef.fromJson(j['ayah'] as Map<String, dynamic>);
    if ((narration == null || narration.isEmpty) && ayah == null) {
      throw const FormatException('مشهد بلا سرد ولا آيات');
    }
    final audio = j['audio'] as String?;
    return StoryScene(
      emoji: j['emoji'] as String? ?? '📖',
      image: j['image'] as String?,
      narration: narration,
      ayah: ayah,
      audio: audio,
      audioMarks: _marks(j['audio_marks'], audio: audio, text: narration),
    );
  }
}

/// قصة مصوّرة. لا تظهر للأطفال إلا بعد موافقة المراجع الشرعي.
class Story {
  const Story({
    required this.id,
    required this.title,
    required this.icon,
    required this.bands,
    required this.sourceType,
    required this.sourceNote,
    required this.contentVerified,
    required this.scenes,
    this.lesson,
    this.endAudio,
    this.endAudioMarks,
    this.audioLicense,
  });

  final String id;
  final String title;
  final String icon;
  final Set<AgeBand> bands;
  final String sourceType;
  final String sourceNote;
  final bool contentVerified;
  final List<StoryScene> scenes;

  /// العبرة في سطر واحد، تُعرض في آخر القصة.
  final String? lesson;

  /// صوت الراوي لصفحة النهاية («انتهت القصة» ثم العبرة).
  final String? endAudio;

  /// بداية كل كلمة من العبرة في [endAudio] (بعد «انتهت القصة»).
  final List<int>? endAudioMarks;

  /// ترخيص صوت الراوي؛ إلزامي متى كان للقصة أي صوت.
  final String? audioLicense;

  /// للقصة راوٍ: لكل مشهد فيها صوت يُقرأ.
  bool get narrated => scenes.any((s) => s.audio != null);

  bool visibleFor(AgeBand band) => contentVerified && bands.contains(band);

  factory Story.fromJson(Map<String, dynamic> j) {
    final scenes = [
      for (final s in (j['scenes'] as List<dynamic>? ?? const []))
        StoryScene.fromJson(s as Map<String, dynamic>),
    ];
    if (scenes.length < 3) {
      throw const FormatException('القصة تحتاج 3 مشاهد على الأقل');
    }
    final source = j['source_type'] as String?;
    final note = j['source_note'] as String?;
    if (source == null || note == null || note.trim().isEmpty) {
      throw const FormatException('القصة بلا مصدر');
    }
    if (source == 'quran' && scenes.every((s) => s.ayah == null)) {
      throw const FormatException('قصة قرآنية بلا آيات');
    }
    final bands = {
      for (final b in (j['bands'] as List<dynamic>? ?? const []))
        if (AgeBand.byName(b as String) case final band?) band,
    };
    if (bands.isEmpty) throw const FormatException('القصة بلا فئة');
    final endAudio = j['end_audio'] as String?;
    final license = j['audio_license'] as String?;
    final anyAudio = endAudio != null || scenes.any((s) => s.audio != null);
    if (anyAudio && (license == null || license.trim().isEmpty)) {
      throw const FormatException('الصوت بلا audio_license (الترخيص إلزامي)');
    }
    return Story(
      id: j['id'] as String,
      title: j['title'] as String,
      icon: j['icon'] as String? ?? '📖',
      bands: bands,
      sourceType: source,
      sourceNote: note,
      contentVerified: j['content_verified'] as bool? ?? false,
      scenes: scenes,
      lesson: j['lesson'] as String?,
      endAudio: endAudio,
      endAudioMarks: _marks(j['end_audio_marks'],
          audio: endAudio, text: j['lesson'] as String?),
      audioLicense: license,
    );
  }

  factory Story.fromJsonString(String s) =>
      Story.fromJson(jsonDecode(s) as Map<String, dynamic>);
}
