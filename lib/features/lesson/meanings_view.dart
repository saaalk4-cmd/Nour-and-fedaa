import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/tafsir.dart';

/// المعاني محفوظة في التطبيق لسور المنهج (tool/fetch_muyassar.py)، وnull لغيرها.
final meaningsProvider =
    FutureProvider.family<SurahMeanings?, int>((ref, surah) async {
  try {
    return SurahMeanings.fromJsonString(
        await rootBundle.loadString('assets/content/tafsir/$surah.json'));
  } catch (_) {
    return null;
  }
});

/// معاني آيات مفردة من سور أخرى (tool/gen_asma.py)، وnull ما لم يدخل ملفها.
final verseMeaningsProvider = FutureProvider<VerseMeanings?>((ref) async {
  try {
    return VerseMeanings.fromJsonString(
        await rootBundle.loadString('assets/content/tafsir/ayat.json'));
  } catch (_) {
    return null;
  }
});

/// معنى آية: من معاني سورتها إن كانت في التطبيق، وإلا فمن الآيات المفردة.
final ayahMeaningProvider =
    FutureProvider.family<AyahTafsir?, ({int surah, int ayah})>((ref,
            at) async =>
        (await ref.watch(meaningsProvider(at.surah).future))
            ?.tafsirOf(at.ayah) ??
        (await ref.watch(verseMeaningsProvider.future))?.of(at.surah, at.ayah));

/// المعنى للناشئة والمراهقين: الفهم قبل الحفظ.
bool showsMeanings(AgeBand band) =>
    band == AgeBand.nashia || band == AgeBand.murahiqun;

/// «معاني الآيات»: مطويّة، يفتحها الطفل متى أراد.
class MeaningsPanel extends ConsumerWidget {
  const MeaningsPanel({super.key, required this.surah, this.highlight});

  final int surah;

  /// الآية الجارية تلاوتها (1…) لتمييز معناها.
  final int? highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(meaningsProvider(surah)).valueOrNull;
    if (m == null) return const SizedBox.shrink();
    return Card(
      key: const Key('meanings_panel'),
      color: const Color(0xFFF5F0FF),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ExpansionTile(
        key: const Key('meanings_toggle'),
        shape: const Border(),
        leading: EmojiOrText('📘', size: 26),
        title: const Text('معاني الآيات',
            style: TextStyle(
                color: AppColors.navy,
                fontSize: 19,
                fontWeight: FontWeight.w800)),
        subtitle: const Text('من التفسير الميسّر'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (var i = 0; i < m.meanings.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: highlight == i + 1
                    ? AppColors.gold.withValues(alpha: 0.3)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('﴿${displayDigits(i + 1)}﴾ ${m.meanings[i]}',
                  style: const TextStyle(
                      color: AppColors.navy, fontSize: 17, height: 1.8)),
            ),
          Text(m.source,
              style: TextStyle(
                  color: AppColors.navy.withValues(alpha: 0.8), fontSize: 12)),
        ],
      ),
    );
  }
}

/// معنى آية واحدة (في «سمّعني»).
class AyahMeaning extends ConsumerWidget {
  const AyahMeaning({super.key, required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(meaningsProvider(surah)).valueOrNull?.of(ayah);
    if (text == null) return const SizedBox.shrink();
    return Container(
      key: const Key('ayah_meaning'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F0FF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: EmojiText('📘 المعنى: $text',
          style: const TextStyle(
              color: AppColors.navy, fontSize: 16, height: 1.8)),
    );
  }
}

/// عنوان معنى الآية: «معناها» لآية واحدة، أو الآيات التي يشرحها المعنى معًا.
String meaningTitle(int first, int last) => first == last
    ? 'معناها في التفسير الميسّر'
    : last - first == 1
        ? 'معنى الآيتين ${displayDigits(first)} و${displayDigits(last)} في التفسير الميسّر'
        : 'معنى الآيات ${displayDigits(first)}–${displayDigits(last)} في التفسير الميسّر';

/// معنى الآية تحت شرحها في دروس التدبّر وأسماء الله الحسنى: نص التفسير الميسّر
/// كما في مصدره، وعنوان يذكر الآيات التي يشرحها معًا، والمصدر تحته.
class TafsirMeaningCard extends ConsumerWidget {
  const TafsirMeaningCard({super.key, required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m =
        ref.watch(ayahMeaningProvider((surah: surah, ayah: ayah))).valueOrNull;
    if (m == null) return const SizedBox.shrink();
    return Container(
      key: const Key('tafsir_meaning'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F0FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD9CCF5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const EmojiOrText('📘', size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(meaningTitle(m.first, m.last),
                    key: const Key('tafsir_meaning_title'),
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(m.text,
              key: const Key('tafsir_meaning_text'),
              style: const TextStyle(
                  color: AppColors.navy, fontSize: 17, height: 1.8)),
          const SizedBox(height: 4),
          Text(m.source,
              style: TextStyle(
                  color: AppColors.navy.withValues(alpha: 0.8), fontSize: 12)),
        ],
      ),
    );
  }
}
