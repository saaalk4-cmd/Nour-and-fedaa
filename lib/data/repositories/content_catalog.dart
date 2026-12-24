import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/arabic_digits.dart';
import '../../domain/arabic_fold.dart';
import '../../domain/lesson.dart';
import '../../domain/level_check.dart';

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

  /// ما الذي لم يُراجع بعد: تلاوة من المصحف، أو لغة، أو اختبار المستوى.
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

/// المصدر كما يُكتب لولي الأمر: بلا أسماء ملفات المشروع وأدواته.
String forParents(String sourceNote) =>
    sourceNote.replaceAll(_filePaths, '').replaceAll(_tools, '').trim();

/// كم درسًا روجع، وما الباقي بالضبط، محسوبًا من السجل نفسه.
String reviewSummary(List<SourceEntry> all) {
  final lessons = all.where((e) => e.isLesson);
  final rest = <String, int>{};
  for (final e in all) {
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
        if (a.endsWith('.json') &&
            (a.startsWith(_lessons) || a.startsWith(_levelChecks)))
          a
    ];
    final out = <SourceEntry>[];
    for (var i = 0; i < files.length; i += _together) {
      out.addAll(await Future.wait(files.skip(i).take(_together).map(_entry)));
    }
    return out;
  }

  static const _lessons = 'assets/content/lessons/';
  static const _levelChecks = 'assets/content/levelcheck/';

  Future<SourceEntry> _entry(String file) async {
    // بلا حفظ في الذاكرة: السجل يمر على كل الملفات، ولا يحتاج منها إلا سطرًا.
    final raw = await _bundle.loadString(file, cache: false);
    return file.startsWith(_lessons)
        ? _lesson(Lesson.fromJsonString(raw))
        : _levelCheck(raw);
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
                : l.section == 'arabic' && l.sourceType == 'educational'
                    ? 'لغة عربية بلا محتوى ديني'
                    : 'دروس أخرى',
        audioStatus: l.steps.any((s) => s.type == StepType.surah)
            ? 'تلاوة أونلاين للشيخ محمد أيوب (مجمع الملك فهد) • الترخيص مؤكَّد'
            : l.hasAudio
                ? 'موجود • الترخيص: ${l.audioLicense}'
                : 'لم يُسجَّل بعد',
      );

  /// خطوات لا كلام لنا فيها: السورة نفسها، وترتيب آياتها، والنجوم.
  static const _recitation = {StepType.surah, StepType.order, StepType.reward};

  static SourceEntry _levelCheck(String raw) {
    final c = LevelCheck.fromJsonString(raw);
    final verified =
        (jsonDecode(raw) as Map<String, dynamic>)['content_verified'] == true;
    return SourceEntry(
      title: 'اختبار المستوى – ${c.band.label}',
      sourceTypes: {for (final q in c.questions) q.sourceType},
      sources: {
        for (final q in c.questions)
          if (q.source.isNotEmpty) q.source
      },
      verified: verified,
      waiting: verified ? null : 'اختبار المستوى',
      note: '${displayDigits(c.questions.length)} سؤالًا',
    );
  }
}
