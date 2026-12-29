import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/fill_or_scroll.dart';
import '../../core/widgets/tactile.dart';
import '../listening/listening_tile.dart';

/// تظهر عند بلوغ الحد اليومي: لطيفة وبلا لوم، والتمديد من لوحة ولي الأمر.
class TimeUpScreen extends StatelessWidget {
  const TimeUpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: NightSky(
        // النجوم حول الفانوس، والكلام تحتها.
        words: const Rect.fromLTRB(0, 0.42, 1, 1),
        child: SafeArea(
          child: FillOrScroll(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                // الفانوس نام: رسالة لطيفة أن وقت اليوم انتهى، بلا ضغط للعودة الآن.
                const Mascot(size: 188, pose: MascotPose.sleep, light: 0.6),
                const SizedBox(height: 24),
                const Text(
                  'انتهى وقت اليوم',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.cream,
                      fontSize: 32,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'نلتقي غدًا إن شاء الله، جرّبوا نشاطًا معًا بعيدًا عن الشاشة',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.cream, fontSize: 18),
                ),
                // الاستماع والشاشة مطفأة لا يُحسب من وقتها، فيبقى بابه مفتوحًا.
                const ListeningTile(margin: EdgeInsets.only(top: 28)),
                const Spacer(),
                TextButton(
                  key: const Key('timeup_parent'),
                  onPressed: () => context.push('/parent'),
                  child: const Text('ولي الأمر',
                      style: TextStyle(color: AppColors.gold, fontSize: 18)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
