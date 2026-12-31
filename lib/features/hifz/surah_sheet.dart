import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/phone_bars.dart';
import '../../core/widgets/tactile.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/hifz_sky.dart';
import 'lantern.dart';

/// ما يختاره الطفل لسورة من «سماء حفظي».
enum SurahAction { listen, recite, quiz, seal }

/// ورقة السورة: فانوسها وأيام تدريبها، وأربع طرق للتدرب عليها.
Future<SurahAction?> showSurahSheet(BuildContext context, SurahLight light) =>
    showModalBottomSheet<SurahAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      // ورقة كريمية فوق سماء ليل.
      builder: (_) =>
          PhoneBars(on: AppColors.cream, child: _SurahSheet(light: light)),
    );

class _SurahSheet extends StatelessWidget {
  const _SurahSheet({required this.light});

  final SurahLight light;

  @override
  Widget build(BuildContext context) {
    void pick(SurahAction a) => Navigator.pop(context, a);
    final due = light.due;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 104,
                  height: 128,
                  alignment: Alignment.center,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: NightSky.gradient,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: SurahLantern.of(light, width: 62),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('سورة ${light.name}',
                          key: const Key('sheet_name'),
                          style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 25,
                              height: 1.3,
                              fontWeight: FontWeight.w800)),
                      Text(
                          light.parts == 0
                              ? ayahCount(light.ayahs)
                              : '${ayahCount(light.ayahs)} في '
                                  '${partCount(light.parts)}',
                          style: TextStyle(
                              color: AppColors.navy.withValues(alpha: 0.7),
                              fontSize: 16,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text(
                          light.sealed
                              ? '${light.status} منذ ${shortDate(light.sealedOn!)}'
                              : light.status,
                          key: const Key('sheet_status'),
                          style: const TextStyle(
                              color: Color(0xFF1F7F55),
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!light.sealed) ...[
              _Days(light: light),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Expanded(
                  child: _Choice(
                    tapKey: const Key('sheet_listen'),
                    color: AppColors.emerald,
                    icon: Icons.volume_up_rounded,
                    label: 'اسمع وردّد',
                    onTap: () => pick(SurahAction.listen),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Choice(
                    tapKey: const Key('sheet_recite'),
                    color: const Color(0xFF2F6B55),
                    icon: Icons.mic_rounded,
                    label: 'سمّعني',
                    onTap: () => pick(SurahAction.recite),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Choice(
                    tapKey: const Key('sheet_quiz'),
                    color: due ? AppColors.terracotta : AppColors.violet,
                    icon: due ? Icons.replay_rounded : Icons.extension_rounded,
                    label: due ? 'راجعها اليوم' : 'أكمل الآية',
                    onTap: () => pick(SurahAction.quiz),
                  ),
                ),
                if (!light.sealed) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Choice(
                      tapKey: const Key('sheet_seal'),
                      color: AppColors.gold,
                      ink: AppColors.navy,
                      seal: true,
                      label: 'ختم الحفظ',
                      onTap: () => pick(SurahAction.seal),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              light.sealed
                  ? 'راجعها من حين لآخر حتى تبقى في ذاكرتك.'
                  : 'حين تحفظها سمّعها غيبًا لأهلك، ثم يكتب ولي أمرك رمزه '
                      'فيوضع عليها ختم الحفظ.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.navy.withValues(alpha: 0.75),
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// أيام التدريب السبعة: شعلة لكل يوم، ومقاطع السورة الطويلة تحتها، فيرى الطفل
/// كم بقي ليكتمل النور.
class _Days extends StatelessWidget {
  const _Days({required this.light});

  final SurahLight light;

  @override
  Widget build(BuildContext context) {
    const all = SurahLight.fullAfter;
    final days = light.days;
    final left = [
      if (days < all) dayLeft(all - days),
      if (light.partsLeft > 0) partLeft(light.partsLeft),
    ].join(' و');
    return Semantics(
      container: true,
      label: left.isEmpty
          ? 'اكتمل نور الفانوس'
          : 'بقي $left حتى يكتمل نور الفانوس',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    for (var i = 0; i < all; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: i < days
                            ? const Icon3D('flame', size: 32)
                            : Icon(Icons.local_fire_department_outlined,
                                size: 32,
                                color: AppColors.navy.withValues(alpha: 0.5)),
                      ),
                  ],
                ),
              ),
              if (light.parts > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Row(
                    key: const Key('sheet_parts'),
                    children: [
                      for (var i = 0; i < light.parts; i++)
                        Expanded(
                          child: Container(
                            height: 10,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: light.done.contains(i)
                                  ? hifzGreen
                                  : AppColors.navy.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                left.isEmpty
                    ? 'اكتمل نور الفانوس! سمّعها غيبًا لأهلك.'
                    : 'بقي $left حتى يكتمل نور الفانوس',
                key: const Key('sheet_days'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «يوم واحد / يومان / 3 أيام» (الباقي لا يزيد على سبعة).
String dayLeft(int n) => switch (n) {
      1 => 'يوم واحد',
      2 => 'يومان',
      _ => '${displayDigits(n)} أيام',
    };

/// «مقطع واحد / مقطعان / 3 مقاطع» (لا تزيد مقاطع سورة على تسعة).
String partLeft(int n) => switch (n) {
      1 => 'مقطع واحد',
      2 => 'مقطعان',
      _ => '${displayDigits(n)} مقاطع',
    };

class _Choice extends StatelessWidget {
  const _Choice({
    required this.tapKey,
    required this.color,
    required this.label,
    required this.onTap,
    this.icon,
    this.seal = false,
    this.ink = Colors.white,
  });

  final Key tapKey;
  final Color color;
  final Color ink;
  final String label;
  final IconData? icon;
  final bool seal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: tapKey,
        color: color,
        radius: 22,
        depth: 5,
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              seal
                  ? const HifzSeal(size: 36)
                  : Icon(icon, color: ink, size: 36),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: TextStyle(
                        color: ink, fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );
}
