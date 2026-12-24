import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'emoji3d.dart';

/// بدل درس أو قصة أوقفها فريق براق مؤقتًا للمراجعة: رسالة هادئة وزر رجوع.
class PausedContentScreen extends StatelessWidget {
  const PausedContentScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.cream,
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              key: const Key('content_paused'),
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmojiOrText('🛠️', size: 72),
                const SizedBox(height: 16),
                const Text(
                  'نراجع هذا الدرس الآن',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 24,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'يرجع قريبًا إن شاء الله.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.navy.withValues(alpha: 0.7),
                      fontSize: 18),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('رجوع'),
                ),
              ],
            ),
          ),
        ),
      );
}
