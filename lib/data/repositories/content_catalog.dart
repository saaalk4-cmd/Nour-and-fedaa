import 'package:flutter/services.dart';

import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/arabic_fold.dart';
import '../../domain/lesson.dart';
import '../../domain/level_check.dart';
import 'placement_repository.dart';

/// سطر في سجل المصادر الذي يراه ولي الأمر.
class SourceEntry {
  SourceEntry({
    required this.title,
    required this.sourceTypes,
    required this.sources,
    required this.verified,
    this.waiting,
    this.note,
    this.audioStatus,
  });

  final String title;
  final Set<String> sourceTypes;
  final Set<String> sources;
  final bool verified;

  /// ما الذي لم يُراجع: تلاوة من المصحف، أو لغة بلا محتوى ديني.
  final String? waiting;
  final String? note;

  /// حالة الصوت (للدروس فقط).
  final String? audioStatus;

  bool get isLesson => audioStatus != null;

  late final String typesLabel =
      sourceTypes.map((s) => sourceTypeLabels[s] ?? s).join('، ');

  /// ما يُبحث فيه، بكتابة موحّدة ([foldArabic]).
  late final String searchText =
      foldArabic('$title $typesLabel ${sources.join(' ')}');
}

final _filePaths = RegExp(r' (?:من|في) assets/[\w/]+');
final _tools = RegExp(r'\s*\S+ tool/[\w/.]+');
final _lessonIds = RegExp(r': [a-z]\w*_\w+(?:، [a-z]\w*_\w+)*|'
    r' \([a-z]\w*_\w+\)');

/// المصدر كما يُكتب لولي الأمر: بلا أسماء ملفات المشروع وأدواته، ولا رموز
/// الدروس، وبالاسم الذي تعرفنا به الأسرة.
String forParents(String sourceNote) => sourceNote
    .replaceAll(_filePaths, '')
    .replaceAll(_tools, '')
    .replaceAll(_lessonIds, '')
    .replaceAll('صاحب المشروع', 'فريق براق')
    .trim();

/// كم درسًا روجع، وما الباقي بالضبط، محسوبًا من السجل نفسه.
String reviewSummary(List<SourceEntry> all) {
  final lessons = all.where((e) => e.isLesson);
  final rest = <String, int>{};
  for (final e in lessons) {
    if (!e.verified) rest.update(e.waiting!, (n) => n + 1, ifAbsent: () => 1);
  }
  final done = 'الدروس التي تمت مراجعتها: '
      '${displayDigits(lessons.where((e) => e.verified).length)} '
      'من ${displayDigits(lessons.length)}.';
  if (rest.isEmpty) return done;
  return '$done الباقي: ${[
    for (final MapEntry(:key, :value) in rest.entries)
      '$key (${displayDigits(value)})'
  ].join('، ')}.';
}

const sourceTypeLabels = {
  'quran': 'القرآن الكريم',
  'sahih_sunnah': 'السنة الصحيحة',
  'seerah': 'السيرة',
  'scholars': 'أقوال أهل العلم',
  'educational': 'تعليمي عام',
};

/// يبني سجل مصادر كل محتوى مضمَّن في التطبيق، من ملفات assets نفسها،
/// فلا يمكن أن يختلف السجل عن المحتوى الفعلي.
class ContentCatalog {
  ContentCatalog({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  /// كم ملفًا يُقرأ معًا: أسرع بكثير من ملف بعد ملف على الهواتف الضعيفة.
  static const _together = 40;

  Future<List<SourceEntry>> entries() async {
    final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
    final files = [
      for (final a in manifest.listAssets()..sort())
        if (a.startsWith(_lessons) && a.endsWith('.json')) a
    ];
    final out = <SourceEntry>[];
    for (var i = 0; i < files.length; i += _together) {
      out.addAll(await Future.wait(files.skip(i).take(_together).map(_entry)));
    }
    final checks = PlacementRepository(bundle: _bundle);
    for (final band in AgeBand.values) {
      final check = await checks.checkFor(band);
      if (check != null) out.add(_levelCheck(check));
    }
    return out;
  }

  static const _lessons = 'assets/content/lessons/';

  Future<SourceEntry> _entry(String file) async {
    // بلا حفظ في الذاكرة: السجل يمر على كل الملفات، ولا يحتاج منها إلا سطرًا.
    return _lesson(
        Lesson.fromJsonString(await _bundle.loadString(file, cache: false)));
  }

  static SourceEntry _lesson(Lesson l) => SourceEntry(
        title: 'درس: ${l.title}${l.subtitle == null ? '' : ' – ${l.subtitle}'}',
        sourceTypes: {l.sourceType},
        sources: {if (l.sourceNote != null) forParents(l.sourceNote!)},
        verified: l.contentVerified,
        waiting: l.contentVerified
            ? null
            : l.steps.every((s) => _recitation.contains(s.type))
                ? 'تلاوة من المصحف كما هو'
                : _language(l)
                    ? _languageOnly
                    : 'دروس أخرى',
        audioStatus: voiceOf(l),
      );

  /// الصوت كما هو في ملف الدرس: التلاوة، ثم كلامنا، مسجَّل كله أو بعضه أو لا.
  static String voiceOf(Lesson l) {
    final spoken = l.steps.where((s) => _spoken.contains(s.type));
    final done = spoken.where((s) => s.audio != null).length;
    final all = l.audio != null || done == spoken.length;
    return [
      if (l.steps.any((s) => _recited.contains(s.type)))
        'تلاوة الشيخ محمد أيوب (مجمع الملك فهد)',
      if (spoken.isNotEmpty)
        all || done > 0
            ? '${all ? 'الكلام' : 'بعض الكلام'} مسجَّل '
                '(${l.audioLicense!.split(' (').first})'
            : 'الكلام لم يُسجَّل بعد',
    ].join(' • ');
  }

  static const _recited = {StepType.surah, StepType.ayah};
  static const _spoken = {StepType.listen, StepType.choose, StepType.read};

  /// خطوات لا كلام لنا فيها: السورة نفسها، وترتيب آياتها، والنجوم.
  static const _recitation = {StepType.surah, StepType.order, StepType.reward};

  /// درس لغة: لا محتوى ديني فيه يُراجَع.
  static bool _language(Lesson l) =>
      l.section == 'arabic' && l.sourceType == 'educational';
  static const _languageOnly = 'لغة عربية بلا محتوى ديني';

  /// أسئلة الاختبار من الدروس نفسها، فمراجعته مراجعة دروسه.
  static SourceEntry _levelCheck(LevelCheck c) {
    final religious = [
      for (final q in c.questions)
        if (!_language(q.lesson)) q.lesson
    ];
    final verified =
        religious.isNotEmpty && religious.every((l) => l.contentVerified);
    return SourceEntry(
      title: 'اختبار المستوى – ${c.band.label}',
      sourceTypes: {for (final q in c.questions) q.lesson.sourceType},
      sources: {
        'أسئلة من دروس التطبيق كما هي: ${{
          for (final q in c.questions) '«${q.lesson.title}»'
        }.join('، ')}'
      },
      verified: verified,
      waiting: verified
          ? null
          : religious.isEmpty
              ? _languageOnly
              : 'اختبار المستوى',
      note: '${displayDigits(c.questions.length)} أسئلة على الأكثر',
    );
  }
}
