import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/celebration.dart';
import '../../core/widgets/fill_or_scroll.dart';
import 'onboarding_scaffold.dart';

class ReadyScreen extends StatelessWidget {
  const ReadyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      canGoBack: false,
      title: 'كل شيء جاهز',
      subtitle: 'يمكنك تغيير المسار أو المستوى في أي وقت من لوحة ولي الأمر',
      child: FillOrScroll(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            const Spacer(),
            const ConfettiBurst(
              child: Mascot(size: 190, pose: MascotPose.clap),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: GoldButton(
                key: const Key('start_first_session'),
                label: 'ابدأ الحصة الأولى',
                // أول نجاح في أول دقيقتين: الحصة 1 مباشرة، والرئيسية خلفها.
                onPressed: () {
                  context.go('/home');
                  context.push('/session/1');
                },
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('enter_home'),
              onPressed: () => context.go('/home'),
              child: const Text('ادخل إلى الرئيسية',
                  style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }
}
