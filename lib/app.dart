import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_text_scaler.dart';
import 'core/widgets/day_watch.dart';
import 'core/widgets/first_sight.dart';
import 'core/widgets/phone_bars.dart';
import 'core/widgets/phone_width.dart';
import 'core/widgets/recitation_notice.dart';
import 'core/widgets/save_notice.dart';
import 'core/widgets/stay_awake.dart';
import 'core/widgets/usage_tracker.dart';
import 'features/boot/boot_screen.dart';

/// إعدادات الراحة من ركن الوالدين، تُقرأ عند التشغيل وتتغير فورًا.
final calmModeProvider = StateProvider<bool>((_) => false);
final bigTextProvider = StateProvider<bool>((_) => false);

class BuraqApp extends ConsumerWidget {
  const BuraqApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'براق',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // 'ar' من غير مصر عشان أي أرقام تطلعها مكتبة فلاتر تبقى إنجليزي (0123).
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final calm = ref.watch(calmModeProvider);
        final big = ref.watch(bigTextProvider);
        return MediaQuery(
          data: mq.copyWith(
            disableAnimations: mq.disableAnimations || calm,
            textScaler: AppTextScaler(mq.textScaler, larger: big),
          ),
          child: EdgeToEdge(
            child: PortraitPhones(
              child: StayAwake(
                child: DayWatch(
                  child: UsageTracker(
                    child: RecitationNotice(
                      child: FirstSight(
                        mark: BootScreen.mark,
                        child: PhoneWidth(
                          child: SaveNotice(child: child ?? const SizedBox()),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      routerConfig: ref.watch(routerProvider),
    );
  }
}
