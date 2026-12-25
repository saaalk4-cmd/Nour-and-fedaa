import 'dart:convert';

import 'age_band.dart';
import 'read_along.dart';

enum StepType {
  listen,
  repeat,
  choose,
  surah,
  hadith,
  reward,

  /// ألعاب: توصيل أزواج، ترتيب، بطاقات الذاكرة.
  match,
  order,
  memory,

  /// تتبّع حرف بالإصبع ([LessonStep.prompt] هو الحرف).
  trace,

  /// قطعة قراءة ([LessonStep.prompt] هو النص)، تتقري أو تتسمع، وبعدها أسئلة الفهم.
  read,

  /// آية بالمرجع ([LessonStep.surah] و[LessonStep.ayah]) من المصدر نفسه، بكلمات
  /// ملوّنة ([LessonStep.words]) وتلاوتها، وتحتها الشرح ([LessonStep.prompt]).
  /// لدروس التجويد (المثال) والفقه (الدليل، وقد يكون مقطعًا [LessonStep.span])
  /// والتدبّر (ومعها معنى الآية [LessonStep.meaning]): النص من المصحف لا يُكتب يدويًا.
  ayah,
}

/// خطوة في الدرس: استماع، ترديد، اختيار، أو مكافأة.
class LessonStep {
  const LessonStep(
    this.type, {
    this.times = 0,
    this.stars = 0,
    this.prompt,
    this.question,
    this.options = const [],
    this.optionLabels = const [],
    this.answer = 0,
    this.surah = 0,
    this.repeatEach = 1,
    this.hadith,
    this.audio,
    this.audioMarks,
    this.pairs = const [],
    this.items = const [],
    this.pictures = const [],
    this.cards = const [],
    this.count = 0,
    this.tip,
    this.ayah = 0,
    this.words = const [],
    this.span,
    this.meaning = false,
  });

  final StepType type;

  /// خطوة ayah، أو choose على آية: رقم الآية في [surah] (0 = بلا آية)،
  /// وأرقام الكلمات الملوّنة من 0 بترتيبها في الآية (بلا علامات الوقف، انظر
  /// ayahTokens). يتحقق منها tool/tajweed_check.py على نص المصدر.
  final int ayah;
  final List<int> words;

  /// مقطع من آية طويلة: رقما أول كلمة وآخر كلمة معروضتين (من 0، شاملتين)،
  /// فتظهر الكلمات بينهما وحدها و«…» مكان المحذوف، كما تُذكر الآية دليلًا في
  /// كتب الفقه. null = الآية كاملة. الكلمات الملوّنة داخل المقطع.
  final (int, int)? span;

  /// خطوة ayah في دروس التدبّر: يظهر تحت الشرح معنى الآية من «التفسير الميسّر»
  /// كما هو في assets/content/tafsir (لسور المنهج)، بمصدره. لا يُكتب المعنى هنا.
  final bool meaning;

  /// عدد مرات الترديد (لخطوة repeat).
  final int times;

  /// عدد النجوم الممنوحة (لخطوة reward).
  final int stars;

  /// خطوة choose: رمز كبير يُعرض (حرف أو إيموجي)، والسؤال، والخيارات،
  /// وتسميات اختيارية تحت كل خيار، وفهرس الإجابة الصحيحة.
  final String? prompt;
  final String? question;
  final List<String> options;
  final List<String> optionLabels;
  final int answer;

  /// خطوة surah: رقم السورة، وعدد مرات تكرار كل آية (1 استماع، 3 حفظ).
  final int surah;
  final int repeatEach;

  /// خطوة hadith: معرّف الحديث في assets/content/hadith.
  final String? hadith;

  /// خطوة choose: صوت يقرأ السؤال وخياراته (زر سماعة). ترخيصه هو audio_license للدرس.
  final String? audio;

  /// بداية كل كلمة منطوقة في [audio] بالمللي ثانية: كلمات السؤال (أو القطعة)،
  /// ثم كلمات الخيارات بترتيبها إن نطقها الصوت («…، أو …»)، لتلوين ما يُقرأ الآن.
  final List<int>? audioMarks;

  /// خطوة choose: سطر القاعدة الذي يظهر بعد الإجابة الصحيحة (لماذا هي الصحيحة).
  /// نص فقط بلا صوت، لمن يقرؤون (لا يُعرض لمن لا نص لهم).
  final String? tip;

  /// عدد كلمات السؤال (أو القطعة) في أول الصوت.
  int get leadWords =>
      readAlongWords((type == StepType.read ? prompt : question) ?? '').length;

  /// الخيار الذي يقرؤه الصوت عند الكلمة [word]، و«أو» بعده تبقى له حتى يبدأ
  /// التالي (-1 في السؤال، أو إن لم تُنطق الخيارات).
  int optionAt(int word) {
    final lead = leadWords;
    if (audioMarks == null || audioMarks!.length == lead || word < lead) {
      return -1;
    }
    var end = lead;
    for (var i = 0; i < options.length; i++) {
      end +=
          readAlongWords(options[i]).length + (i + 1 < options.length ? 1 : 0);
      if (word < end) return i;
    }
    return options.length - 1;
  }

  /// خطوة match: أزواج [يمين، يسار] يوصّلها الطفل.
  final List<(String, String)> pairs;

  /// خطوة order: العناصر بترتيبها الصحيح (تُعرض مخلوطة). إن كانت فارغة
  /// و[surah] محدّدة، فالعناصر أول [count] آيات من نص السورة الموثّق.
  final List<String> items;

  /// خطوة order: صورة (إيموجي) لكل عنصر بنفس ترتيب [items]، فتظهر العناصر
  /// بطاقات كبيرة بالصور. فارغة = بلاطات نص عادية.
  final List<String> pictures;

  /// خطوة memory: رموز تُكرَّر كل منها مرتين وتُقلب.
  final List<String> cards;

  /// خطوة order من سورة: عدد الآيات المرتّبة.
  final int count;

  factory LessonStep.fromJson(Map<String, dynamic> j) {
    final type = StepType.values.firstWhere(
      (t) => t.name == j['type'],
      orElse: () => throw FormatException('نوع خطوة غير معروف: ${j['type']}'),
    );
    final options =
        ((j['options'] as List<dynamic>?) ?? const []).cast<String>();
    final labels =
        ((j['option_labels'] as List<dynamic>?) ?? const []).cast<String>();
    final answer = (j['answer'] as int?) ?? 0;
    if (type == StepType.choose) {
      if (j['question'] == null || options.length < 2) {
        throw const FormatException('خطوة اختيار بلا سؤال أو خيارات كافية');
      }
      if (answer < 0 || answer >= options.length) {
        throw const FormatException('فهرس الإجابة خارج الخيارات');
      }
      if (labels.isNotEmpty && labels.length != options.length) {
        throw const FormatException('عدد التسميات لا يطابق الخيارات');
      }
    }
    final pairs = [
      for (final p in (j['pairs'] as List<dynamic>?) ?? const [])
        ((p as List<dynamic>)[0] as String, p[1] as String),
    ];
    final items = ((j['items'] as List<dynamic>?) ?? const []).cast<String>();
    final cards = ((j['cards'] as List<dynamic>?) ?? const []).cast<String>();
    final pictures =
        ((j['pictures'] as List<dynamic>?) ?? const []).cast<String>();
    if (pictures.isNotEmpty &&
        (type != StepType.order || pictures.length != items.length)) {
      throw const FormatException('عدد الصور لا يطابق عناصر الترتيب');
    }
    final count = (j['count'] as int?) ?? 0;
    if (type == StepType.match && pairs.length < 2) {
      throw const FormatException('لعبة توصيل بأقل من زوجين');
    }
    if (type == StepType.trace &&
        (j['prompt'] is! String || (j['prompt'] as String).isEmpty)) {
      throw const FormatException('تتبّع بلا حرف');
    }
    if (type == StepType.memory && cards.length < 2) {
      throw const FormatException('لعبة ذاكرة بأقل من بطاقتين');
    }
    final surah = (j['surah'] as int?) ?? 0;
    if (type == StepType.order &&
        items.length < 2 &&
        (surah == 0 || count < 2)) {
      throw const FormatException('لعبة ترتيب بلا عناصر كافية');
    }
    if ((type == StepType.surah || (type == StepType.order && items.isEmpty)) &&
        (surah < 1 || surah > 114)) {
      throw const FormatException('رقم السورة غير صالح');
    }
    if (type == StepType.hadith && j['hadith'] is! String) {
      throw const FormatException('خطوة حديث بلا معرّف');
    }
    final ayah = (j['ayah'] as int?) ?? 0;
    final words = ((j['words'] as List<dynamic>?) ?? const []).cast<int>();
    if (type == StepType.ayah || ayah != 0 || words.isNotEmpty) {
      if (type != StepType.ayah && type != StepType.choose) {
        throw const FormatException('مرجع الآية لخطوة آية أو اختيار فقط');
      }
      if (surah < 1 || surah > 114 || ayah < 1 || ayah > 286) {
        throw const FormatException('مرجع آية غير صالح');
      }
      var last = -1;
      for (final w in words) {
        if (w <= last) {
          throw const FormatException('الكلمات الملوّنة بترتيبها وبلا تكرار');
        }
        last = w;
      }
      if (words.isEmpty) throw const FormatException('آية بلا كلمات ملوّنة');
    }
    final rawSpan = j['span'];
    (int, int)? span;
    if (rawSpan != null) {
      if (ayah == 0 ||
          rawSpan is! List ||
          rawSpan.length != 2 ||
          rawSpan.any((x) => x is! int)) {
        throw const FormatException('مقطع الآية: رقما كلمتين على آية');
      }
      final from = rawSpan[0] as int, to = rawSpan[1] as int;
      if (from < 0 || to < from || words.any((w) => w < from || w > to)) {
        throw const FormatException('الكلمات الملوّنة خارج مقطع الآية');
      }
      span = (from, to);
    }
    if (type == StepType.ayah &&
        (j['prompt'] is! String || (j['prompt'] as String).trim().isEmpty)) {
      throw const FormatException('خطوة آية بلا شرح');
    }
    final meaning = j['meaning'];
    if (meaning != null && (meaning is! bool || type != StepType.ayah)) {
      throw const FormatException('معنى الآية لخطوة آية فقط (true أو false)');
    }
    final tip = j['tip'] as String?;
    if (tip != null && (type != StepType.choose || tip.trim().isEmpty)) {
      throw const FormatException('سطر القاعدة لخطوة اختيار فقط، وبنص');
    }
    final audio = j['audio'] as String?;
    // ما قد ينطقه الصوت: السؤال وحده، أو السؤال ثم الخيارات بينها «أو».
    final lead = type == StepType.read
        ? j['prompt'] as String?
        : type == StepType.choose
            ? j['question'] as String?
            : null;
    final leadWords = lead == null ? 0 : readAlongWords(lead).length;
    final marks = parseMarks(j['audio_marks'], audio: audio, counts: {
      if (lead != null) leadWords,
      if (type == StepType.choose)
        leadWords +
            options.fold<int>(0, (n, o) => n + readAlongWords(o).length) +
            options.length -
            1,
    });
    return LessonStep(
      type,
      times: (j['times'] as int?) ?? 0,
      stars: (j['stars'] as int?) ?? 0,
      prompt: j['prompt'] as String?,
      question: _unbroken(j['question'] as String?),
      options: options,
      optionLabels: labels,
      answer: answer,
      surah: surah,
      repeatEach: (j['repeat_each'] as int?) ?? 1,
      hadith: j['hadith'] as String?,
      audio: audio,
      audioMarks: marks,
      pairs: pairs,
      items: items,
      pictures: pictures,
      cards: cards,
      count: count,
      tip: tip,
      ayah: ayah,
      words: words,
      span: span,
      meaning: meaning == true,
    );
  }

  /// كلمة نقص من وسطها حرف («بَـ…ـتٌ») تبقى في سطر واحد: ينقسم السطر بعد النقاط
  /// لولا حرف الوصل هذا، وهو لا يُرى.
  static String? _unbroken(String? text) => text?.replaceAll('…ـ', '…\u200Dـ');
}

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.band,
    required this.sourceType,
    required this.steps,
    this.subtitle,
    this.section,
    this.icon,
    this.audio,
    this.audioLicense,
    this.level = 1,
    this.sourceNote,
    this.contentVerified = false,
  });

  final String id;
  final String title;
  final String? subtitle;

  /// القسم/البلاطة التي يظهر فيها الدرس (مثل t_adab).
  final String? section;

  /// أيقونة الدرس (إيموجي) تُعرض للبراعم بدل العنوان المكتوب.
  final String? icon;

  /// مسار ملف الصوت في assets (null = لم يُسجَّل بعد).
  final String? audio;

  /// مصدر ترخيص الصوت؛ إلزامي متى وُجد [audio].
  final String? audioLicense;

  bool get hasAudio => audio != null;

  /// مستوى الدرس داخل مساره (1–[kMaxLessonLevel])، يُقارن بنتيجة اختبار المستوى.
  /// المستوى 4 («عربيتي المتقدمة») لا يبدأ منه اختبار المستوى: يصله الطفل بعد الثالث.
  final int level;

  /// مسار اختبار المستوى الذي يتبعه قسم الدرس (null = قسم بلا اختبار).
  String? get placementTrack => switch (section) {
        'arabic' => 'arabic',
        'prayer' => 'salah',
        'aqeedah' => 'maa_la_yasa',
        'quran' => 'quran',
        _ => null,
      };

  /// البراعم لا يقرؤون: لا نعرض لهم عنوانًا مكتوبًا (العنوان للأهل).
  bool get textFreeForChild => band == AgeBand.buraem;
  final AgeBand band;

  /// quran | sahih_sunnah | seerah | scholars | educational
  final String sourceType;
  final String? sourceNote;
  final bool contentVerified;
  final List<LessonStep> steps;

  static const sourceTypes = {
    'quran',
    'sahih_sunnah',
    'seerah',
    'scholars',
    'educational',
  };

  /// أرقام السور التي تُتلى في الدرس.
  Set<int> get surahs => {
        for (final s in steps)
          if (s.type == StepType.surah) s.surah
      };

  /// النجوم التي يمنحها الدرس عند إتمامه (من خطوة المكافأة).
  int get rewardStars => steps
      .where((s) => s.type == StepType.reward)
      .fold(0, (sum, s) => sum + s.stars);

  factory Lesson.fromJson(Map<String, dynamic> j) {
    final band = AgeBand.byName(j['band'] as String?);
    if (band == null) throw FormatException('فئة غير معروفة: ${j['band']}');
    final source = j['source_type'] as String?;
    if (source == null || !sourceTypes.contains(source)) {
      throw FormatException('source_type مفقود أو غير صالح: $source');
    }
    final steps = (j['steps'] as List<dynamic>? ?? const [])
        .map((e) => LessonStep.fromJson(e as Map<String, dynamic>))
        .toList();
    if (steps.isEmpty) throw const FormatException('الدرس بلا خطوات');
    final audio = j['audio'] as String?;
    final license = j['audio_license'] as String?;
    final anyAudio = audio != null || steps.any((s) => s.audio != null);
    if (anyAudio && (license == null || license.trim().isEmpty)) {
      throw const FormatException('الصوت بلا audio_license (الترخيص إلزامي)');
    }
    return Lesson(
      id: j['id'] as String,
      title: j['title'] as String,
      subtitle: j['subtitle'] as String?,
      section: j['section'] as String?,
      icon: j['icon'] as String?,
      audio: audio,
      audioLicense: license,
      level: _level(j['level']),
      band: band,
      sourceType: source,
      sourceNote: j['source_note'] as String?,
      contentVerified: (j['content_verified'] as bool?) ?? false,
      steps: steps,
    );
  }

  factory Lesson.fromJsonString(String s) =>
      Lesson.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

/// أعلى مستوى لدرس. اختبار المستوى يبدأ بالطفل من 3 على الأكثر (kMaxStartLevel).
const kMaxLessonLevel = 4;

int _level(Object? v) {
  final l = (v as int?) ?? 1;
  if (l < 1 || l > kMaxLessonLevel) {
    throw FormatException('مستوى الدرس خارج 1–$kMaxLessonLevel: $l');
  }
  return l;
}
