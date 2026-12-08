import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/tactile.dart';
import '../../data/lesson_audio.dart';
import '../../data/providers.dart';
import '../../domain/adhkar_card.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hadith.dart';
import '../../data/repositories/settings_repository.dart';

/// ملفات الصوت الموجودة في الحزمة (لإظهار زر الاستماع فقط إن وُجد صوت مراجَع).
final _audioAssetsProvider = FutureProvider<Set<String>>((ref) async {
  try {
    final m = await AssetManifest.loadFromAssetBundle(rootBundle);
    return m
        .listAssets()
        .where((a) => a.startsWith('assets/audio/adhkar/'))
        .toSet();
  } catch (_) {
    return const {};
  }
});

/// بطاقات الأذكار للفئة: من دروس قسم «أذكاري» المعتمدة فقط.
final adhkarCardsProvider = FutureProvider.autoDispose
    .family<List<AdhkarCard>, AgeBand>((ref, band) async {
  final lessons = await ref.watch(
      sectionLessonsProvider((section: SectionIds.adhkar, band: band)).future);
  final repo = ref.watch(hadithRepositoryProvider);
  final hadiths = <String, Hadith>{};
  for (final l in lessons.where((l) => l.contentVerified)) {
    for (final s in l.steps) {
      final id = s.hadith;
      if (id != null && !hadiths.containsKey(id)) {
        hadiths[id] = await repo.byId(id);
      }
    }
  }
  final audio = await ref.watch(_audioAssetsProvider.future);
  return AdhkarCard.build(lessons, hadiths, audioAssets: audio);
});

const _purple = Color(0xFF7A6BB0);

/// «بطاقات أذكاري»: بطاقة لكل ذكر، يقلّبها الطفل ويحفظها.
class AdhkarCardsScreen extends ConsumerStatefulWidget {
  const AdhkarCardsScreen({super.key});

  @override
  ConsumerState<AdhkarCardsScreen> createState() => _AdhkarCardsScreenState();
}

class _AdhkarCardsScreenState extends ConsumerState<AdhkarCardsScreen> {
  final _pages = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final band = child?.band() ?? AgeBand.atfal;
    final cards = ref.watch(adhkarCardsProvider(band));
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _purple,
        foregroundColor: Colors.white,
        title: const Text('بطاقات أذكاري'),
      ),
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر تحميل البطاقات\n$e')),
        data: (list) => list.isEmpty
            ? const _Empty()
            : Column(
                children: [
                  const SizedBox(height: 18),
                  Expanded(
                    child: PageView.builder(
                      key: const Key('adhkar_pages'),
                      controller: _pages,
                      itemCount: list.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _Card(card: list[i], index: i),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Dots(count: list.length, page: _page),
                  const SizedBox(height: 24),
                ],
              ),
      ),
    );
  }
}

class _Card extends ConsumerStatefulWidget {
  const _Card({required this.card, required this.index});

  final AdhkarCard card;
  final int index;

  @override
  ConsumerState<_Card> createState() => _CardState();
}

class _CardState extends ConsumerState<_Card> {
  bool _playing = false;

  Future<void> _play() async {
    final path = widget.card.audio;
    if (path == null || _playing) return;
    setState(() => _playing = true);
    await ref.read(lessonAudioProvider).playAsset(path);
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    return Container(
      key: Key('adhkar_card_${widget.index}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: _purple.withValues(alpha: 0.35), width: 3),
        boxShadow: [
          BoxShadow(
              color: _purple.withValues(alpha: 0.35),
              offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [Color(0xFF9283C9), _purple],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter),
              borderRadius: BorderRadius.vertical(top: Radius.circular(29)),
            ),
            child: Row(
              children: [
                EmojiOrText(c.icon ?? '🤲', size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(c.title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('قال رسول الله ﷺ:',
                      style: TextStyle(
                          color: AppColors.navy.withValues(alpha: 0.7),
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  for (final p in c.phrases)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1EEFA),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('«$p»',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 25,
                              height: 1.9,
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700)),
                    ),
                  const SizedBox(height: 4),
                  Text('عن ${c.narrator} • ${c.reference}',
                      key: Key('adhkar_ref_${widget.index}'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.navy.withValues(alpha: 0.6),
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          if (c.audio != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Tactile(
                tapKey: Key('adhkar_play_${widget.index}'),
                color: _purple,
                radius: 30,
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                onTap: _play,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_playing ? Icons.graphic_eq : Icons.volume_up_rounded,
                        color: Colors.white, size: 30),
                    const SizedBox(width: 8),
                    const Text('استمع',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.page});

  final int count;
  final int page;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == page ? 26 : 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: i == page ? _purple : _purple.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('${displayDigits(page + 1)} من ${displayDigits(count)}',
              key: const Key('adhkar_counter'),
              style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
        ],
      );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Mascot(size: 150, pose: MascotPose.sleep),
            SizedBox(height: 12),
            Text('البطاقات قادمة قريبًا',
                style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}
