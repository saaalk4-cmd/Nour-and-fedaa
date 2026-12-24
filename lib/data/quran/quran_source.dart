import 'dart:convert';

import 'package:http/http.dart' as http;

import 'quran_client.dart';

/// آية واحدة: نصها كما في المصدر ورابط تلاوتها.
class Ayah {
  const Ayah({
    required this.number,
    required this.numberInSurah,
    required this.text,
    required this.audioUrl,
  });

  /// رقم الآية في المصحف كله (1–6236).
  final int number;
  final int numberInSurah;
  final String text;
  final String audioUrl;
}

class Surah {
  const Surah({
    required this.number,
    required this.name,
    required this.ayahs,
    this.basmala,
  });

  final int number;
  final String name;
  final List<Ayah> ayahs;

  /// البسملة تُعرض وتُتلى قبل السورة (غير الفاتحة والتوبة)، بلا رقم.
  final Ayah? basmala;

  /// روابط التلاوة كاملة: البسملة ثم الآيات.
  List<String> get recitation => [
        if (basmala case final b?) b.audioUrl,
        for (final a in ayahs) a.audioUrl,
      ];
}

class QuranDataException implements Exception {
  const QuranDataException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// مصدر نص القرآن وتلاوته (أونلاين).
abstract class QuranSource {
  Future<Surah> surah(int number);
}

/// عدد آيات السور المستخدمة في التطبيق (رواية حفص)، للتحقق من سلامة ما يصل.
/// لا تُضاف سورة إلى الدروس قبل إضافة عددها هنا.
const kKnownAyahCounts = {
  1: 7,
  78: 40,
  79: 46,
  80: 42,
  81: 29,
  82: 19,
  83: 36,
  84: 25,
  85: 22,
  86: 17,
  87: 19,
  88: 26,
  89: 30,
  90: 20,
  91: 15,
  92: 21,
  93: 11,
  94: 8,
  95: 8,
  96: 19,
  97: 5,
  98: 8,
  99: 8,
  100: 11,
  101: 11,
  102: 8,
  103: 3,
  104: 9,
  105: 5,
  106: 4,
  107: 7,
  108: 3,
  109: 6,
  110: 3,
  111: 5,
  112: 4,
  113: 5,
  114: 6,
};

const kQuranTextAttribution =
    'نص المصحف: مشروع تنزيل (Tanzil) عبر AlQuran Cloud';
const kQuranAudioAttribution =
    'التلاوة: الشيخ محمد أيوب (تسجيل مجمع الملك فهد لطباعة المصحف الشريف)';

/// معرّف التلاوة في AlQuran Cloud (آية آية). يُغيَّر هنا فقط عند تبديل القارئ.
const kQuranReciter = 'ar.muhammadayyoub';

/// AlQuran Cloud: النص العثماني من مشروع تنزيل، والتلاوة آية آية ([kQuranReciter]).
class AlQuranCloudSource implements QuranSource {
  AlQuranCloudSource({http.Client? client, this.reciter = kQuranReciter})
      : _client = client ?? quranClient();

  final http.Client _client;
  final String reciter;
  final Map<int, Surah> _cache = {};

  static const _base = 'https://api.alquran.cloud/v1/surah';

  /// الاستجابة الخام للسورة (النص والتلاوة) كما يرسلها المصدر.
  Future<List<Map<String, dynamic>>> fetchEditions(int n) => _editions(n);

  Future<List<Map<String, dynamic>>> _editions(int n) async {
    final res = await _client
        .get(Uri.parse('$_base/$n/editions/quran-uthmani,$reciter'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw QuranDataException('تعذّر تحميل السورة (${res.statusCode})');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Surah> surah(int number) async {
    final cached = _cache[number];
    if (cached != null) return cached;
    final parsed = parseSurah(number, await _editions(number),
        fatiha: number == 1 || number == 9 ? null : await _fatihaEditions());
    return _cache[number] = parsed;
  }

  List<Map<String, dynamic>>? _fatiha;
  Future<List<Map<String, dynamic>>> _fatihaEditions() async =>
      _fatiha ??= await _editions(1);
}

String _clean(String s) => s.replaceAll('﻿', '').trim();

/// يحوّل استجابة المصدر إلى سورة بعد التحقق منها. [fatiha]: بيانات الفاتحة
/// لأخذ نص البسملة وتلاوتها من المصدر نفسه (لا يُكتب نص قرآني يدويًا).
Surah parseSurah(
  int number,
  List<Map<String, dynamic>> editions, {
  List<Map<String, dynamic>>? fatiha,
}) {
  Map<String, dynamic> byFormat(List<Map<String, dynamic>> eds, String f) =>
      eds.firstWhere(
        (e) => (e['edition'] as Map)['format'] == f,
        orElse: () => throw const QuranDataException('بيانات السورة ناقصة'),
      );
  final text = byFormat(editions, 'text');
  final audio = byFormat(editions, 'audio');
  final tAyahs = (text['ayahs'] as List).cast<Map<String, dynamic>>();
  final aAyahs = (audio['ayahs'] as List).cast<Map<String, dynamic>>();

  final expected = kKnownAyahCounts[number];
  if (text['number'] != number ||
      text['numberOfAyahs'] != tAyahs.length ||
      tAyahs.length != aAyahs.length ||
      (expected != null && tAyahs.length != expected)) {
    throw QuranDataException('فشل التحقق من عدد آيات السورة $number');
  }

  String? basmalaText;
  Ayah? basmala;
  if (fatiha != null) {
    final ft = byFormat(fatiha, 'text');
    final fa = byFormat(fatiha, 'audio');
    final b = (ft['ayahs'] as List).first as Map<String, dynamic>;
    final ba = (fa['ayahs'] as List).first as Map<String, dynamic>;
    basmalaText = _clean(b['text'] as String);
    basmala = Ayah(
      number: b['number'] as int,
      numberInSurah: 0,
      text: basmalaText,
      audioUrl: ba['audio'] as String,
    );
  }

  final ayahs = <Ayah>[];
  for (var i = 0; i < tAyahs.length; i++) {
    final t = tAyahs[i];
    final a = aAyahs[i];
    if (t['number'] != a['number'] || t['numberInSurah'] != i + 1) {
      throw QuranDataException('ترتيب آيات السورة $number غير متطابق');
    }
    var s = _clean(t['text'] as String);
    if (i == 0 && basmalaText != null && s.startsWith('$basmalaText ')) {
      s = s.substring(basmalaText.length + 1);
    }
    ayahs.add(Ayah(
      number: t['number'] as int,
      numberInSurah: i + 1,
      text: s,
      audioUrl: a['audio'] as String,
    ));
  }
  return Surah(
    number: number,
    name: _clean(text['name'] as String),
    ayahs: ayahs,
    basmala: basmala,
  );
}

/// يخزّن الاستجابة الخام لكل سورة على الجهاز بعد أول تحميل ناجح.
abstract class QuranCacheStore {
  Future<String?> read(int surah);
  Future<void> write(int surah, String payload);
}

/// السورة من الجهاز إن سبق تحميلها، وإلا من الإنترنت ثم تُحفظ.
/// المحفوظ يمرّ بالتحقق نفسه (عدد الآيات وترتيبها) في كل مرة؛ وإن فشل يُعاد التحميل.
class CachingQuranSource implements QuranSource {
  CachingQuranSource({required this.remote, required this.cache});

  final AlQuranCloudSource remote;
  final QuranCacheStore cache;
  final Map<int, Surah> _memory = {};

  /// ما حُفظ على الهاتف من بيانات السورة (null = لا شيء يصلح).
  Future<List<Map<String, dynamic>>?> _kept(int n) async {
    final hit = await cache.read(n);
    if (hit == null) return null;
    try {
      final eds = (jsonDecode(hit) as List).cast<Map<String, dynamic>>();
      // المحفوظ بتلاوة قارئ آخر (قبل تبديل القارئ) يُعاد تحميله.
      final sameReciter =
          eds.any((e) => (e['edition'] as Map)['identifier'] == remote.reciter);
      return sameReciter ? eds : null;
    } catch (_) {
      return null; // تالف
    }
  }

  static bool _needsFatiha(int n) => n != 1 && n != 9;

  /// السورة من الهاتف وحده، بلا إنترنت (null = لم تُحفظ بعد).
  Future<Surah?> saved(int number) async {
    final m = _memory[number];
    if (m != null) return m;
    final eds = await _kept(number);
    final fatiha = _needsFatiha(number) ? await _kept(1) : null;
    if (eds == null || (_needsFatiha(number) && fatiha == null)) return null;
    try {
      return _memory[number] = parseSurah(number, eds, fatiha: fatiha);
    } on QuranDataException {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _editions(int n) async {
    final kept = await _kept(n);
    if (kept != null) return kept;
    final fresh = await remote.fetchEditions(n);
    await cache.write(n, jsonEncode(fresh));
    return fresh;
  }

  @override
  Future<Surah> surah(int number) async {
    final m = _memory[number];
    if (m != null) return m;
    Surah build(List<Map<String, dynamic>> eds,
            List<Map<String, dynamic>>? fatiha) =>
        parseSurah(number, eds, fatiha: fatiha);
    final needsFatiha = _needsFatiha(number);
    try {
      return _memory[number] = build(
          await _editions(number), needsFatiha ? await _editions(1) : null);
    } on QuranDataException {
      // ربما المحفوظ قديم أو تالف: تحميل جديد مرة واحدة.
      final eds = await remote.fetchEditions(number);
      final fat = needsFatiha ? await remote.fetchEditions(1) : null;
      final s = build(eds, fat);
      await cache.write(number, jsonEncode(eds));
      if (fat != null) await cache.write(1, jsonEncode(fat));
      return _memory[number] = s;
    }
  }
}
