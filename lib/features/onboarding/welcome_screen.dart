import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import 'onboarding_scaffold.dart';

/// أول ما يراه الأهل: سماء الليل، والفانوس يلوّح، وأقسام الرحلة تطفو حوله.
/// وزر «ابدأ» ثابت أسفلها، فلا يختفي على الهاتف الصغير أو مع الخط الكبير.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _icons = ['quran', 'prayer', 'aqeedah', 'arabic', 'adhkar'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightSky(
        // النجوم أعلى السماء وعلى جانبي الكلام.
        words: const Rect.fromLTRB(0.1, 0.34, 0.9, 1),
        child: SafeArea(
          child: Column(children: [
            Expanded(
              // ما فوق الزر يُمرَّر حين تقصر الشاشة، ويصغر الفانوس قبل ذلك.
              child: LayoutBuilder(builder: (context, box) {
                final short = box.maxHeight < 560;
                final pad = EdgeInsets.fromLTRB(
                    28, short ? 12 : 28, 28, short ? 8 : 20);
                return SingleChildScrollView(
                  padding: pad,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        minHeight: max(0, box.maxHeight - pad.vertical)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        BrandMark(width: short ? 96 : 130),
                        SizedBox(height: short ? 6 : 12),
                        Mascot(
                            size: short ? 104 : 170,
                            light: 1,
                            interactive: true),
                        SizedBox(height: short ? 6 : 18),
                        Text(
                          'أهلًا بك في براق',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.cream,
                            fontSize: short ? 32 : 38,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: short ? 2 : 10),
                        Text(
                          'رحلة تعلّم من سنتين إلى 14 سنة',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.cream.withValues(alpha: 0.8),
                            fontSize: 19,
                          ),
                        ),
                        SizedBox(height: short ? 12 : 26),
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
                        SizedBox(height: short ? 12 : 22),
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
                                        Flexible(
                                          child: Text(t,
                                              style: const TextStyle(
                                                  color: AppColors.cream,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700)),
                                        ),
                                      ]),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 4, 28, 24),
              child: SizedBox(
                width: double.infinity,
                child: GoldButton(
                  label: 'ابدأ',
                  onPressed: () => context.go('/onboarding/account'),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
