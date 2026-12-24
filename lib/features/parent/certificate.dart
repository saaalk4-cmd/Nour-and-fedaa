import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import '../../domain/hifz_sky.dart' show shortDate;
import '../hifz/lantern.dart';

/// ما تشهد به الشهادة: وحدة أو مستوى من المنهج، أو سورة ختمها ولي الأمر في
/// «سماء حفظي»، أو الفاتحة وجزء عمّ كاملًا.
enum CertificateKind {
  unit('بإتمام وحدة', '🏅'),
  level('بإتمام مستوى', '🎓'),
  surah('بحفظ سورة', '🏮'),
  juz('بحفظ', '🏮');

  const CertificateKind(this.line, this.emoji);

  /// بين اسم الطفل وعنوان الشهادة.
  final String line;
  final String emoji;

  bool get hifz => this == surah || this == juz;

  /// نص المشاركة مع صورة الشهادة.
  String message(String nickname, String title) => switch (this) {
        unit => 'مبارك لـ$nickname إتمام وحدة «$title»! شهادة من براق $emoji',
        level => 'مبارك لـ$nickname إتمام مستوى «$title»! شهادة من براق $emoji',
        surah => 'مبارك لـ$nickname حفظ سورة $title! شهادة من براق $emoji',
        juz => 'مبارك لـ$nickname حفظ $title! شهادة من براق $emoji',
      };
}

/// شهادة إتمام أو حفظ: يراها ولي الأمر ويشاركها أو يطبعها.
/// المشاركة من لوحة ولي الأمر فقط، لا من شاشات الطفل.
class CertificateCard extends StatelessWidget {
  const CertificateCard({
    super.key,
    required this.nickname,
    required this.unitTitle,
    required this.date,
    this.bandLabel,
    this.kind = CertificateKind.unit,
  });

  final CertificateKind kind;
  final String nickname;
  final String unitTitle;

  /// فئة المنهج (null في شهادات الحفظ).
  final String? bandLabel;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final d = shortDate(date);
    if (kind.hifz) return _hifz(d);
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
                Text(kind.line,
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
                EmojiOrText(kind.emoji, size: 44),
                const SizedBox(height: 10),
                Text(bandLabel == null ? d : 'منهج $bandLabel • $d',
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

  /// شهادة الحفظ من «سماء حفظي»: الفانوس المنوّر وعليه الختم في سماء الليل.
  Widget _hifz(String d) {
    TextStyle style(double size, Color color) => TextStyle(
        color: color,
        fontSize: size,
        height: 1.35,
        fontWeight: FontWeight.w800);
    const gold = Color(0xFFFFD98A);
    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: NightSky.gradient,
          borderRadius: BorderRadius.circular(24),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 6),
        ),
        child: CustomPaint(
          painter: const NightSkyPainter(0),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
            child: FittedBox(
              child: SizedBox(
                width: 320,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SurahLantern(glow: 1, sealed: true, width: 92),
                    const SizedBox(height: 14),
                    Text('شهادة حفظ', style: style(32, gold)),
                    const SizedBox(height: 10),
                    Text('يسعد براق أن يهنّئ', style: style(16, Colors.white)),
                    Text(nickname,
                        key: const Key('certificate_name'),
                        textAlign: TextAlign.center,
                        style: style(38, Colors.white)),
                    Text(kind.line,
                        key: const Key('certificate_kind'),
                        style: style(16, Colors.white)),
                    Text(unitTitle,
                        textAlign: TextAlign.center, style: style(32, gold)),
                    Text('عن ظهر قلب', style: style(16, Colors.white)),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const BrandMark(width: 54),
                          Text(d, style: style(14, Colors.white70)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
  String? bandLabel,
  CertificateKind kind = CertificateKind.unit,
  DateTime? date,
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
            date: date ?? DateTime.now(),
            kind: kind,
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
                text: kind.message(nickname, unitTitle),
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
