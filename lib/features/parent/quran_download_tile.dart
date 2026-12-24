import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quran/quran_download.dart';
import '../../domain/arabic_digits.dart';
import '../hifz/lantern.dart' show hifzGreen;

/// «التلاوة بلا إنترنت»: كم سورة من سور الحفظ على الهاتف، وتحميل الباقي مرة
/// واحدة على الواي فاي.
class QuranDownloadTile extends ConsumerStatefulWidget {
  const QuranDownloadTile({super.key});

  @override
  ConsumerState<QuranDownloadTile> createState() => _QuranDownloadTileState();
}

class _QuranDownloadTileState extends ConsumerState<QuranDownloadTile> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(quranDownloadProvider.notifier).count();
    });
  }

  static String _words(QuranDownloadState d) {
    final saved = 'محفوظ على الهاتف ${displayDigits(d.saved.length)} '
        'من ${displayDigits(d.surahs.length)} سورة';
    final rest = 'نحو ${displayDigits(d.megabytesLeft)} ميجابايت';
    if (d.running) return 'يُحمَّل الآن: سورة ${d.now}. $saved.';
    if (d.surahs.isEmpty) return 'لتعمل سور الحفظ بلا إنترنت.';
    if (d.complete) return 'سور الحفظ كلها على الهاتف، وتعمل بلا إنترنت.';
    if (d.failed) {
      return 'توقف التحميل، تأكد من الاتصال بالإنترنت. $saved. المس هنا لتكمل.';
    }
    if (d.saved.isEmpty) {
      return 'كل آية يسمعها طفلك تُحفظ على الهاتف. '
          'والمس هنا لتحميل سور الحفظ كلها مرة واحدة على الواي فاي ($rest).';
    }
    return '$saved. المس هنا لتحميل الباقي على الواي فاي ($rest).';
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(quranDownloadProvider);
    final download = ref.read(quranDownloadProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: const Key('offline_quran_tile'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(
              d.complete
                  ? Icons.download_done_rounded
                  : Icons.download_for_offline_outlined,
              color: d.complete ? const Color(0xFF1F7F55) : null),
          title: const Text('التلاوة بلا إنترنت'),
          subtitle: Text(_words(d), key: const Key('offline_quran_words')),
          trailing: d.running
              ? IconButton(
                  key: const Key('offline_quran_stop'),
                  tooltip: 'أوقف التحميل',
                  onPressed: download.stop,
                  icon: const Icon(Icons.stop_circle_outlined))
              : d.complete
                  ? null
                  : const Icon(Icons.chevron_right),
          onTap: d.running || d.complete ? null : download.start,
        ),
        if (d.running)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                key: const Key('offline_quran_bar'),
                value: d.saved.length / d.surahs.length,
                minHeight: 8,
                color: hifzGreen,
                backgroundColor: const Color(0xFFEFE6D4),
              ),
            ),
          ),
      ],
    );
  }
}
