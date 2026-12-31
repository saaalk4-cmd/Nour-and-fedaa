import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/first_sight.dart';
import '../../core/widgets/not_read.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';

/// شاشة البداية: تقرر أين يذهب المستخدم حسب ما أُنجز من التسجيل.
class BootScreen extends ConsumerStatefulWidget {
  const BootScreen({super.key});

  /// يعرضها أندرويد بهذا المقاس قبل أن يرسم التطبيق (tool/ci/res).
  static const mark = BrandMark(width: 160);

  @override
  ConsumerState<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends ConsumerState<BootScreen> {
  /// لم يُقرأ شيء من الهاتف، فلا يعرف التطبيق من أين يبدأ.
  bool _stuck = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  Future<void> _begin() async {
    try {
      await _route();
    } on DatabaseException {
      if (mounted) setState(() => _stuck = true);
    }
  }

  void _again() {
    setState(() => _stuck = false);
    ref.invalidate(accountProvider);
    _begin();
  }

  Future<void> _route() async {
    final app = ref.app;
    final account = await app.read(accountProvider.future);
    // ما فعلته الأسرة على هاتف آخر يصل والتطبيق مفتوح.
    final family = app.read(familySyncProvider.future);
    final hasPin = await app.read(settingsRepositoryProvider).hasPin();
    final repo = app.read(childRepositoryProvider);
    var children = await repo.all();
    if (!mounted) return;

    if (account == null) return context.go('/welcome');
    if (!hasPin) return context.go('/onboarding/pin');
    if (children.isEmpty) {
      // هاتف جديد: أطفال الأسرة في حسابها، ولا بداية بغيرهم.
      await family.timeout(const Duration(seconds: 8), onTimeout: () => false);
      children = await repo.all();
      if (!mounted) return;
    }
    if (children.isEmpty) return context.go('/onboarding/child');
    if (children.length == 1) {
      ref.read(selectedChildIdProvider.notifier).state = children.first.id;
      return context.go('/home');
    }
    context.go('/who');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: _stuck
          ? NotRead(onAgain: _again)
          : const Unfinished(child: Center(child: BootScreen.mark)),
    );
  }
}
