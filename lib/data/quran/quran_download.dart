import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/age_band.dart';
import '../providers.dart';
import 'ayah_audio_cache.dart';
import 'quran_source.dart';

/// حال تلاوات سور الحفظ على الهاتف: ما حُفظ منها، وما يُحمَّل الآن.
class QuranDownloadState {
  const QuranDownloadState({
    this.surahs = const [],
    this.saved = const {},
    this.now,
    this.failed = false,
    this.full = false,
  });

  /// سور الأسرة بترتيب الحفظ (فارغة = لم تُعدّ بعد).
  final List<int> surahs;

  /// ما حُفظ نصه وتلاوته كلها، فيعمل بلا إنترنت.
  final Set<int> saved;

  /// اسم السورة التي تُحمَّل الآن (null = لا تحميل).
  final String? now;

  /// توقف آخر تحميل قبل أن يكتمل: امتلأ الهاتف ([full])، أو انقطع الإنترنت.
  final bool failed, full;

  bool get running => now != null;
  bool get complete => surahs.isNotEmpty && saved.length == surahs.length;

  /// حجم ما بقي بالميجابايت: متوسط الآية في هذه السور 51 كيلوبايت.
  int get megabytesLeft {
    final ayahs = surahs
        .where((n) => !saved.contains(n))
        .fold(0, (sum, n) => sum + (kKnownAyahCounts[n] ?? 0));
    return (ayahs * 51 / 1024).ceil();
  }

  QuranDownloadState copyWith(
          {Set<int>? saved,
          String? now,
          bool failed = false,
          bool full = false}) =>
      QuranDownloadState(
          surahs: surahs,
          saved: saved ?? this.saved,
          now: now,
          failed: failed,
          full: full);
}

/// هل تُسمع السورة كلها بلا إنترنت؟
Future<bool> surahOnPhone(
    QuranSource source, AyahAudioCache sounds, int surah) async {
  final s = source is CachingQuranSource ? await source.saved(surah) : null;
  return s != null && await sounds.hasAll(s.recitation);
}

/// تحميل تلاوات سور الحفظ كلها بطلب من الأهل. يكمل وإن غادروا الشاشة، وما
/// حُمّل يبقى إن توقف.
class QuranDownload extends Notifier<QuranDownloadState> {
  /// كل بداية أو إيقاف ينهي ما قبله.
  int _run = 0;

  @override
  QuranDownloadState build() => const QuranDownloadState();

  /// سور البراعم وحدها لأسرة كل أطفالها براعم، وسور الحفظ كلها لغيرها.
  Future<List<int>> _familySurahs() async {
    final kids = await ref.read(childrenProvider.future);
    final toddlers =
        kids.isNotEmpty && kids.every((k) => k.band() == AgeBand.buraem);
    return ref.read(
        bandSurahsProvider(toddlers ? AgeBand.buraem : AgeBand.atfal).future);
  }

  Future<bool> _isSaved(int n) => surahOnPhone(
      ref.read(quranSourceProvider), ref.read(ayahAudioCacheProvider), n);

  /// يعدّ ما على الهاتف، بلا إنترنت.
  Future<void> count() async {
    if (state.running) return;
    final mine = _run;
    try {
      final surahs = await _familySurahs();
      final saved = {
        for (final n in surahs)
          if (await _isSaved(n)) n
      };
      if (mine != _run) return;
      state = QuranDownloadState(surahs: surahs, saved: saved);
    } catch (_) {/* يبقى العدد القديم، وتُعاد المحاولة مع التحميل */}
  }

  Future<void> start() async {
    if (state.running) return;
    if (state.surahs.isEmpty) await count();
    final mine = ++_run;
    final names = (await ref.read(hifzRepositoryProvider).index()).names;
    for (final n in state.surahs) {
      if (mine != _run) return;
      if (state.saved.contains(n)) continue;
      state = state.copyWith(now: names[n]);
      var ok = false, full = false;
      try {
        final urls = (await ref.read(quranSourceProvider).surah(n)).recitation;
        final sounds = ref.read(ayahAudioCacheProvider);
        await sounds.prefetch(urls, lanes: 3, keepGoing: () => mine == _run);
        ok = await sounds.hasAll(urls);
      } on FileSystemException {
        full = true;
      } catch (_) {/* لا إنترنت: ينتهي التحميل، ويكمل من هنا */}
      if (mine != _run) return;
      if (!ok) {
        state = state.copyWith(failed: true, full: full);
        return;
      }
      state = state.copyWith(saved: {...state.saved, n}, now: names[n]);
    }
    state = state.copyWith();
  }

  void stop() {
    _run++;
    state = state.copyWith();
  }
}

final quranDownloadProvider =
    NotifierProvider<QuranDownload, QuranDownloadState>(QuranDownload.new);

/// يعدّ ما على الهاتف كلما فُتحت شاشته، ولا تنتظره إلا أول مرة: ما عُدّ من قبل
/// يظهر في الحال.
final quranCountProvider = screenData<void>((ref) async {
  final known = ref.read(quranDownloadProvider).surahs.isNotEmpty;
  final count = ref.read(quranDownloadProvider.notifier).count();
  if (!known) await count;
});
