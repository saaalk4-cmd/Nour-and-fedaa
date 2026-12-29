import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/fill_or_scroll.dart';
import '../../core/widgets/tactile.dart';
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

/// ما ينفتح له في فئته الجديدة، ولم يكن في التي قبلها.
const _opens = {
  AgeBand.atfal: [
    ('📚', 'قصص مصوّرة'),
    ('🔤', 'ألعاب الحروف والكلمات'),
    ('📖', 'سور جديدة للحفظ'),
  ],
  AgeBand.nashia: [
    ('🎯', 'هدف وتحدٍّ كل يوم'),
    ('🎙️', 'أحكام التجويد'),
    ('🔍', 'لعبة الكلمات المخفية'),
  ],
  AgeBand.murahiqun: [
    ('🎯', 'هدف جديد كل شهر'),
    ('📓', 'دفتر تدبّر لخواطرك'),
    ('💬', 'اسأل ولي أمرك'),
  ],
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
        child: NightSky(
          // النجوم حول الفانوس، والكلام تحتها.
          words: const Rect.fromLTRB(0, 0.36, 1, 1),
          child: SafeArea(
            child: FillOrScroll(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  const Center(child: PopIn(child: _Lantern())),
                  Text('كبرت يا ${child.nickname}!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 34,
                          height: 1.3,
                          fontWeight: FontWeight.w800)),
                  EmojiText('أصبحت من ${band.genitive} ${_bandEmoji[band]}',
                      key: const Key('graduation_band'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.cream,
                          fontSize: 22,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 18),
                  _Opens(_opens[band]!),
                  const Spacer(),
                  const SizedBox(height: 18),
                  FilledButton(
                    key: const Key('graduation_continue'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(64),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الفانوس فرحًا في نوره: يداه بلون السماء، ولا تُريان بلا نور خلفهما.
class _Lantern extends StatelessWidget {
  const _Lantern();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            Color(0xB3FFD98A),
            Color(0x66FFD98A),
            Color(0x00FFD98A),
          ], stops: [
            0,
            0.55,
            1
          ]),
        ),
        child: const Mascot(size: 172, pose: MascotPose.cheer),
      );
}

/// ما ينتظره الآن، يظهر واحدًا بعد واحد.
class _Opens extends StatelessWidget {
  const _Opens(this.things);

  final List<(String, String)> things;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF26346F),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ينتظرك الآن:',
                style: TextStyle(
                    color: Color(0xFFFFE9BE),
                    fontSize: 17,
                    fontWeight: FontWeight.w700)),
            for (final (i, (emoji, what)) in things.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: PopIn(
                  delayMs: 500 + 250 * i,
                  child: Row(children: [
                    EmojiOrText(emoji, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(what,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      );
}
