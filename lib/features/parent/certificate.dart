import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../domain/arabic_digits.dart';

/// شهادة إتمام وحدة أو مستوى: يراها ولي الأمر ويشاركها أو يطبعها.
/// المشاركة من لوحة ولي الأمر فقط، لا من شاشات الطفل.
class CertificateCard extends StatelessWidget {
  const CertificateCard({
    super.key,
    required this.nickname,
    required this.unitTitle,
    required this.bandLabel,
    required this.date,
    this.isLevel = false,
  });

  /// شهادة إتمام مستوى كامل (سنة دراسية) بدل وحدة.
  final bool isLevel;

  final String nickname;
  final String unitTitle;
  final String bandLabel;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final d =
        '${displayDigits(date.day)}/${displayDigits(date.month)}/${displayDigits(date.year)}';
    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 6),
        ),
        padding: const EdgeInsets.all(24),
        child: FittedBox(
          child: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(width: 90),
                const SizedBox(height: 12),
                const Text('شهادة إتمام',
                    style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 30,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                const Text('يسعد براق أن يهنّئ',
                    style: TextStyle(color: AppColors.navy, fontSize: 16)),
                const SizedBox(height: 6),
                Text(nickname,
                    key: const Key('certificate_name'),
                    style: const TextStyle(
                        color: AppColors.terracotta,
                        fontSize: 34,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(isLevel ? 'بإتمام مستوى' : 'بإتمام وحدة',
                    key: const Key('certificate_kind'),
                    style:
                        const TextStyle(color: AppColors.navy, fontSize: 16)),
                const SizedBox(height: 6),
                Text('«$unitTitle»',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 24,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                Text(isLevel ? '🎓' : '🏅',
                    style: const TextStyle(fontSize: 44)),
                const SizedBox(height: 10),
                Text('منهج $bandLabel • $d',
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.7),
                        fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// معاينة الشهادة وزر المشاركة صورةً.
Future<void> showCertificate(
  BuildContext context, {
  required String nickname,
  required String unitTitle,
  required String bandLabel,
  bool isLevel = false,
}) {
  final boundary = GlobalKey();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      contentPadding: const EdgeInsets.all(16),
      content: SizedBox(
        width: 320,
        child: RepaintBoundary(
          key: boundary,
          child: CertificateCard(
            nickname: nickname,
            unitTitle: unitTitle,
            bandLabel: bandLabel,
            date: DateTime.now(),
            isLevel: isLevel,
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
        FilledButton.icon(
          key: const Key('share_certificate'),
          icon: const Icon(Icons.share),
          label: const Text('مشاركة'),
          onPressed: () async {
            try {
              final ro = boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary;
              final image = await ro.toImage(pixelRatio: 3);
              final png =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              final dir = await getTemporaryDirectory();
              final f = File('${dir.path}/buraq_certificate.png');
              await f.writeAsBytes(png!.buffer.asUint8List());
              await SharePlus.instance.share(ShareParams(
                files: [XFile(f.path, mimeType: 'image/png')],
                text: isLevel
                    ? '$nickname أتمّ مستوى «$unitTitle» في براق 🎓'
                    : '$nickname أتمّ وحدة «$unitTitle» في براق 🏅',
              ));
            } catch (_) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                    content: Text('تعذّرت المشاركة، حاول مرة أخرى')));
              }
            }
          },
        ),
      ],
    ),
  );
}
