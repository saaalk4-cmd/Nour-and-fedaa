import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/fill_or_scroll.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import 'onboarding_scaffold.dart';

/// مقدمة اختبار المستوى. البراعم (2–4) بلا اختبار: يبدؤون من البداية.
class LevelIntroScreen extends ConsumerWidget {
  const LevelIntroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    void ready() => context.go('/onboarding/ready');
    const step = 'الخطوة 3 من 3';
    return child?.band() == AgeBand.buraem
        ? LevelIntro.fromTheStart(
            step: step,
            subtitle: 'فئة البراعم بلا اختبار، يتعلّم الطفل بالاستماع واللعب',
            onNext: ready)
        : LevelIntro(
            step: step,
            title: 'لنتعرّف على مستوى طفلك',
            subtitle: 'دقيقتان فقط، بلا درجات ولا ضغط',
            picture: '📝',
            button: 'ابدأ التعرّف',
            onNext: () => context.go('/onboarding/check'),
            onSkip: ready);
  }
}

/// صورة كبيرة بين العنوان وزرّه.
class LevelIntro extends StatelessWidget {
  const LevelIntro(
      {super.key,
      this.step,
      required this.title,
      this.subtitle,
      required this.picture,
      required this.button,
      required this.onNext,
      this.onSkip});

  /// لمن لا اختبار لفئته، أو تعذّر فتحه.
  const LevelIntro.fromTheStart(
      {Key? key, String? step, String? subtitle, required VoidCallback onNext})
      : this(
            key: key,
            step: step,
            title: 'سنبدأ من البداية',
            subtitle: subtitle,
            picture: '🌱',
            button: 'متابعة',
            onNext: onNext);

  final String? step, subtitle;
  final String title, picture, button;
  final VoidCallback onNext;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) => OnboardingScaffold(
        step: step,
        canGoBack: false,
        title: title,
        subtitle: subtitle,
        child: FillOrScroll(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              const Spacer(),
              EmojiOrText(picture, size: 96),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: GoldButton(label: button, onPressed: onNext),
              ),
              const SizedBox(height: 8),
              if (onSkip != null)
                TextButton(
                  onPressed: onSkip,
                  child:
                      const Text('تخطَّ الآن', style: TextStyle(fontSize: 18)),
                ),
            ],
          ),
        ),
      );
}
