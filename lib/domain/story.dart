import 'dart:convert';

import 'age_band.dart';
import 'read_along.dart';

/// توقيت بداية كل كلمة من [text] في صوت الراوي (بالمللي ثانية).
List<int>? _marks(Object? raw, {String? audio, String? text}) => parseMarks(raw,
    audio: audio, counts: {if (text != null) readAlongWords(text).length});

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

/// قصص الأنبياء عليهم السلام بترتيبها المشهور في كتب القصص، ليقرأها الطفل
/// متسلسلة. ترتيب عرض فقط: لا نذكر للطفل تاريخًا ولا نجزم بما لم يثبت.
const anbiyaOrder = [
  's_adam',
  's_nuh',
  's_salih',
  's_ibrahim',
  's_kaaba',
  's_yusuf_1_bir',
  's_yusuf_2_misr',
  's_ayyub',
  's_musa_baby',
  's_musa_sea',
  's_dawud',
  's_sulayman_1_naml',
  's_sulayman_2_hudhud',
  's_yunus',
  's_zakariya',
  's_isa',
];

/// أقسام رفّ القصص، بترتيب ظهورها في شاشة القصص.
enum StoryCollection {
  anbiya('قصص الأنبياء', '🌟'),
  seerah('من السيرة', '🐪'),
  sahaba('قصص الصحابة', '🌴'),
  tales('حكايات', '🐢');

  const StoryCollection(this.label, this.icon);

  final String label;
  final String icon;

  /// القسم من الحقل `collection` إن وُجد، وإلا من نوع المصدر: قصص القرآن
  /// في التطبيق كلها عن الأنبياء عليهم السلام، والسيرة سيرة، والباقي حكايات.
  /// قصة قرآنية ليست عن نبي تحتاج حقل `collection` يسمّي قسمها.
  static StoryCollection of(String? name, String sourceType) {
    if (name != null) {
      return values.firstWhere((c) => c.name == name,
          orElse: () => throw FormatException('قسم قصة غير معروف: $name'));
    }
    return switch (sourceType) {
      'quran' => anbiya,
      'seerah' => seerah,
      _ => tales,
    };
  }

  /// قصص هذا القسم من [all] بترتيب الرفّ: الأنبياء بـ[anbiyaOrder]، والباقي
  /// بترتيب ملفاته.
  List<Story> storiesOf(Iterable<Story> all) {
    final mine = [
      for (final s in all)
        if (s.collection == this) s,
    ];
    if (this != anbiya) return mine;
    int rank(Story s) {
      final i = anbiyaOrder.indexOf(s.id);
      return i < 0 ? anbiyaOrder.length : i;
    }

    return mine
      ..sort((a, b) {
        final d = rank(a).compareTo(rank(b));
        return d != 0 ? d : a.id.compareTo(b.id);
      });
  }

  /// كل القصص بترتيب شاشة القصص: قسمًا بعد قسم.
  static List<Story> onShelf(Iterable<Story> all) => [
        for (final c in values) ...c.storiesOf(all),
      ];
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
    this.collection = StoryCollection.tales,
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

  /// قسمها على رفّ القصص.
  final StoryCollection collection;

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

  /// المصدر كما يقرؤه الطفل في آخر القصة: بلا أوراق المراجعة (في [sourceNote]).
  String get source =>
      sourceNote.split(RegExp(r' (?:نص الآيات يُعرض|السرد والعبرة) ')).first;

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
      collection: StoryCollection.of(j['collection'] as String?, source),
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
