import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/first_sight.dart';
import '../../core/widgets/not_read.dart';
import '../../data/providers.dart';

class WhoLearnsScreen extends ConsumerWidget {
  const WhoLearnsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 16),
              Text('براق', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text('من سيتعلم اليوم؟',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 32),
              Expanded(
                child: children.when(
                  loading: () => const Unfinished(
                      child: Center(child: CircularProgressIndicator())),
                  error: (_, __) => const NotRead(forParents: true),
                  data: (list) => ListView(
                    children: [
                      for (final c in list) ...[
                        _ChildButton(
                          label:
                              '${c.avatarEmoji} ${c.nickname} — ${c.band().label}',
                          color: AppColors.navy,
                          onTap: () {
                            ref.read(selectedChildIdProvider.notifier).state =
                                c.id;
                            context.go('/home');
                          },
                        ),
                        const SizedBox(height: 20),
                      ],
                    ],
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.push('/parent'),
                icon: const Icon(Icons.lock_outline),
                label: const Text('لوحة ولي الأمر'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChildButton extends StatelessWidget {
  const _ChildButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 110),
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(32),
          ),
        ),
        child: EmojiText(label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      ),
    );
  }
}
