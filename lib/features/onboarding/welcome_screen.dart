import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import 'onboarding_scaffold.dart';

/// أول ما يراه الأهل: سماء الليل، والفانوس يلوّح، وأقسام الرحلة تطفو حوله.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _icons = ['quran', 'prayer', 'aqeedah', 'arabic', 'adhkar'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightSky(
        child: SafeArea(
          // على الموبايلات الصغيرة أو الخط الكبير الشاشة بتتمرّر بدل ما تتقص.
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      children: [
                        const Spacer(flex: 2),
                        const BrandMark(width: 130),
                        const SizedBox(height: 12),
                        const Mascot(size: 170, interactive: true),
                        const SizedBox(height: 18),
                        const Text(
                          'أهلًا بك في براق',
                          style: TextStyle(
                            color: AppColors.cream,
                            fontSize: 38,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'رحلة تعلّم من سنتين إلى 14 سنة',
                          style: TextStyle(
                            color: AppColors.cream.withValues(alpha: 0.8),
                            fontSize: 19,
                          ),
                        ),
                        const SizedBox(height: 26),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          children: [
                            for (var i = 0; i < _icons.length; i++)
                              PopIn(
                                delayMs: 250 + i * 120,
                                child: Icon3D(_icons[i], size: 54),
                              ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (i, (e, t)) in const [
                              ('🎁', 'مجاني بلا إعلانات'),
                              ('📜', 'أحاديث صحيحة بمصدرها'),
                              ('🔒', 'بيانات طفلك على جهازك'),
                            ].indexed)
                              PopIn(
                                delayMs: 900 + i * 150,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: AppColors.gold
                                            .withValues(alpha: 0.5)),
                                  ),
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        EmojiOrText(e, size: 18),
                                        const SizedBox(width: 6),
                                        Text(t,
                                            style: const TextStyle(
                                                color: AppColors.cream,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700)),
                                      ]),
                                ),
                              ),
                          ],
                        ),
                        const Spacer(flex: 3),
                        SizedBox(
                          width: double.infinity,
                          child: GoldButton(
                            label: 'ابدأ',
                            onPressed: () => context.go('/onboarding/account'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
