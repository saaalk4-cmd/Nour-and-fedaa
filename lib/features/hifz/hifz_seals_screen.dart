import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hifz_sky.dart';
import '../parent/certificate.dart';
import 'lantern.dart';

/// «أختام الحفظ» من تقرير ولي الأمر: يختم كل سورة سمعها من طفله غيبًا، ومنها ما
/// حفظه قبل التطبيق، ويرفع ختمًا وُضع خطأ، ويشارك شهادة كل سورة.
class HifzSealsScreen extends ConsumerWidget {
  const HifzSealsScreen({super.key, required this.childId});

  final int childId;

  Future<void> _set(WidgetRef ref, SurahLight l, {required bool seal}) async {
    final app = ref.app;
    final repo = app.read(hifzRepositoryProvider);
    seal
        ? await repo.seal(childId, l.surah)
        : await repo.unseal(childId, l.surah);
    app.invalidate(hifzSkyProvider(childId));
    final sync = app.read(syncServiceProvider);
    seal
        ? sync?.pushChildInBackground(childId)
        : sync?.unsealInBackground(childId, l.surah);
  }

  Future<void> _unseal(
      BuildContext context, WidgetRef ref, SurahLight l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رفع ختم سورة ${l.name}؟'),
        content: const Text('يعود نور فانوسها بقدر أيام التدريب.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              key: const Key('unseal_confirm'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('ارفع الختم')),
        ],
      ),
    );
    if (ok == true && context.mounted) await _set(ref, l, seal: false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sky = ref.watch(hifzSkyProvider(childId));
    final child = ref
        .watch(childrenProvider)
        .valueOrNull
        ?.where((c) => c.id == childId)
        .firstOrNull;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F1E7),
      appBar: AppBar(
          backgroundColor: const Color(0xFFF6F1E7),
          title: const Text('أختام الحفظ')),
      body: sky.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(forParents: true),
        data: (s) => ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 32)
              .clearOfSystemBar(context),
          itemCount: s.lights.length + 1,
          itemBuilder: (_, i) => i == 0
              ? _Intro(sky: s, child: child)
              : _SealRow(
                  light: s.lights[i - 1],
                  onSeal: () => _set(ref, s.lights[i - 1], seal: true),
                  onUnseal: () => _unseal(context, ref, s.lights[i - 1]),
                  onCertificate: child == null
                      ? null
                      : () => showCertificate(context,
                          nickname: child.nickname,
                          unitTitle: s.lights[i - 1].name,
                          kind: CertificateKind.surah,
                          date: s.lights[i - 1].sealedOn),
                ),
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.sky, required this.child});

  final HifzSky sky;
  final Child? child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final kid = child;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              'اسمع السورة من ${kid?.nickname ?? 'طفلك'} غيبًا، ثم ضع ختمها. '
              'اختم أيضًا ما حُفظ قبل التطبيق. الحكم لك وحدك: '
              'التطبيق يحسب أيام التدريب ولا يختم.',
              style: t.bodyMedium?.copyWith(height: 1.7)),
          const SizedBox(height: 10),
          Text(
              'ختمت ${displayDigits(sky.sealed)} '
              'من ${displayDigits(sky.lights.length)} سورة',
              key: const Key('seals_count'),
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          GlossyBar(
              value: sky.sealed / sky.lights.length,
              height: 16,
              color: hifzGreen),
          if (sky.complete && kid != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('juz_certificate'),
              onPressed: () => showCertificate(context,
                  nickname: kid.nickname,
                  unitTitle: 'الفاتحة وجزء عمّ',
                  kind: CertificateKind.juz,
                  date: sky.lastSeal),
              icon: const Icon(Icons.workspace_premium_rounded),
              label: const Text('شهادة حفظ جزء عمّ'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SealRow extends StatelessWidget {
  const _SealRow({
    required this.light,
    required this.onSeal,
    required this.onUnseal,
    required this.onCertificate,
  });

  final SurahLight light;
  final VoidCallback onSeal, onUnseal;
  final VoidCallback? onCertificate;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l = light;
    return Container(
      key: Key('seal_row_${l.surah}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 62,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: NightSky.gradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SurahLantern(glow: l.glow, width: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WholeWords(l.name,
                    style: t.titleMedium!
                        .copyWith(fontWeight: FontWeight.w800, height: 1.3)),
                WholeWords(
                    l.sealed
                        ? 'خُتمت في ${shortDate(l.sealedOn!)}'
                        : l.days > 0
                            ? 'أيام التدريب: ${displayDigits(l.days)}'
                                '${l.midway ? '، والمقاطع المكتملة: ${displayDigits(l.done.length)} من ${displayDigits(l.parts)}' : ''}'
                            : ayahCount(l.ayahs),
                    style: t.bodySmall!.copyWith(
                        color: l.sealed
                            ? const Color(0xFF1F7F55)
                            : AppColors.navy.withValues(alpha: 0.7))),
              ],
            ),
          ),
          if (l.sealed) ...[
            if (onCertificate != null)
              IconButton(
                key: Key('surah_certificate_${l.surah}'),
                tooltip: 'شهادة سورة ${l.name}',
                onPressed: onCertificate,
                icon: const Icon(Icons.workspace_premium_rounded,
                    color: AppColors.deepGold, size: 30),
              ),
            IconButton(
              key: Key('unseal_${l.surah}'),
              tooltip: 'ارفع ختم سورة ${l.name}',
              onPressed: onUnseal,
              icon: const HifzSeal(size: 36),
            ),
          ] else
            OutlinedButton(
              key: Key('seal_${l.surah}'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1F7F55),
                side: const BorderSide(color: hifzGreen, width: 1.5),
                minimumSize: const Size(72, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: onSeal,
              child: Semantics(
                label: 'اختم سورة ${l.name}',
                excludeSemantics: true,
                child: const Text('اختم',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }
}
