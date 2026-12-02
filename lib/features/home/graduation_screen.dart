import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';

/// الفئة الجديدة إن انتقل الطفل لفئة أكبر منذ آخر مرة رأيناه (null = لا جديد).
/// أول مرة نرى الطفل نسجّل فئته فقط بلا احتفال.
AgeBand? graduatedTo(String? lastSeen, AgeBand now) {
  final before = AgeBand.byName(lastSeen);
  if (before == null || now.index <= before.index) return null;
  return now;
}

/// يُقرأ مرة لكل طفل عند فتح الرئيسية، ويسجّل فئته الحالية.
/// المفتاح (رقم الطفل، فئته الآن) بقيمة ثابتة، فلا يُعاد الفحص مع كل نسخة جديدة من الطفل.
final graduationProvider =
    FutureProvider.family<AgeBand?, (int, AgeBand)>((ref, key) async {
  final settings = ref.watch(settingsRepositoryProvider);
  final (id, band) = key;
  final k = 'band_seen_$id';
  final result = graduatedTo(await settings.read(k), band);
  await settings.write(k, band.name);
  return result;
});

/// الأطفال الذين أغلقوا شاشة الاحتفال في هذه الجلسة.
final graduationSeenProvider = StateProvider<Set<int>>((_) => const {});

const _bandEmoji = {
  AgeBand.atfal: '🌿',
  AgeBand.nashia: '🌳',
  AgeBand.murahiqun: '🌟',
};

const _bandPromise = {
  AgeBand.atfal: 'ألعاب حروف وكلمات، وسور جديدة',
  AgeBand.nashia: 'نحو وقراءة، وأحاديث جديدة، وتحدّيات كل يوم',
  AgeBand.murahiqun: 'دروس أعمق في القرآن والحديث والعربية',
};

/// احتفال الانتقال لفئة عمرية أكبر: لحظة يشعر فيها الطفل أنه كبر.
class GraduationScreen extends ConsumerWidget {
  const GraduationScreen({super.key, required this.child, required this.band});

  final Child child;
  final AgeBand band;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: ConfettiBurst(
          count: 110,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Spacer(),
                  PopIn(
                    child: Text('🎓 ${_bandEmoji[band] ?? ''}',
                        style: const TextStyle(fontSize: 96)),
                  ),
                  const SizedBox(height: 20),
                  Text('كبرت يا ${child.nickname}!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 34,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text('أصبحت من ${band.label} (${band.rangeLabel})',
                      key: const Key('graduation_band'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.cream,
                          fontSize: 22,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Text(_bandPromise[band] ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.cream, fontSize: 18)),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 64,
                    child: FilledButton(
                      key: const Key('graduation_continue'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.navy,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: () => ref
                          .read(graduationSeenProvider.notifier)
                          .update((s) => {...s, child.id}),
                      child: const Text('لنبدأ',
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          )),
    );
  }
}
