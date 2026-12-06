import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/phone_width.dart';
import 'core/widgets/usage_tracker.dart';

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
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('ar')],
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
            textScaler: big
                ? TextScaler.linear(mq.textScaler.scale(1) * 1.15)
                : mq.textScaler,
          ),
          child:
              UsageTracker(child: PhoneWidth(child: child ?? const SizedBox())),
        );
      },
      routerConfig: ref.watch(routerProvider),
    );
  }
}
