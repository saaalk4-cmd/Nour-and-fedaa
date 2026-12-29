import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/tactile.dart';
import '../../domain/hifz_sky.dart' show shortDate;
import '../hifz/lantern.dart';
import 'share_picture.dart';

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

/// شهادة إتمام أو حفظ: يراها ولي الأمر ويشاركها أو يطبعها. تركيب واحد بوجهين:
/// الإتمام نهارًا مع الفانوس الفرِح، والحفظ ليلًا مع فانوس السورة المختوم.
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
    final night = kind.hifz;
    final words = night ? Colors.white : AppColors.navy;
    final titles = night ? const Color(0xFFFFD98A) : AppColors.navy;
    TextStyle style(double size, Color color) => TextStyle(
        color: color,
        fontSize: size,
        height: 1.35,
        fontWeight: FontWeight.w800);
    final day = shortDate(date);
    final framed = Container(
      margin: const EdgeInsets.all(9),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.gold, width: 4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: FittedBox(
        child: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (night)
                const SurahLantern(glow: 1, sealed: true, width: 92)
              else
                _Cheer(kind.emoji),
              const SizedBox(height: 14),
              Text(night ? 'شهادة حفظ' : 'شهادة إتمام',
                  style: style(32, titles)),
              const SizedBox(height: 10),
              Text('يسعد براق أن يهنّئ', style: style(16, words)),
              Text(nickname,
                  key: const Key('certificate_name'),
                  textAlign: TextAlign.center,
                  style: style(38, night ? Colors.white : GiftPaper.name)),
              Text(kind.line,
                  key: const Key('certificate_kind'), style: style(16, words)),
              if (night) ...[
                Text(unitTitle,
                    textAlign: TextAlign.center, style: style(32, titles)),
                Text('عن ظهر قلب', style: style(16, words)),
              ] else
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text('«$unitTitle»',
                      textAlign: TextAlign.center,
                      style: style(24, const Color(0xFFFFD98A))),
                ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const BrandMark(width: 54),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                          bandLabel == null ? day : 'منهج $bandLabel • $day',
                          textAlign: TextAlign.end,
                          style: style(14, words.withValues(alpha: 0.7))),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return AspectRatio(
      aspectRatio: 4 / 5,
      child: night
          ? DecoratedBox(
              decoration: const BoxDecoration(gradient: NightSky.gradient),
              child: CustomPaint(
                painter: const NightSkyPainter(0,
                    words: Rect.fromLTRB(0.12, 0.4, 0.88, 1)),
                child: framed,
              ),
            )
          : GiftPaper(child: framed),
    );
  }
}

/// الفانوس فرِحًا في هالة من نور، ومعه وسام الشهادة.
class _Cheer extends StatelessWidget {
  const _Cheer(this.emoji);

  final String emoji;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 200,
        height: 132,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            const Positioned.fill(
              top: -30,
              bottom: -30,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                      radius: 0.5,
                      colors: [Color(0x99FFD98A), Color(0x00FFD98A)]),
                ),
              ),
            ),
            Image.asset('assets/brand/mascot_cheer.png',
                height: 132, excludeFromSemantics: true),
            PositionedDirectional(
                bottom: 0, start: 26, child: EmojiOrText(emoji, size: 36)),
          ],
        ),
      );
}

/// معاينة الشهادة وزر المشاركة صورةً.
Future<void> showCertificate(
  BuildContext context, {
  required String nickname,
  required String unitTitle,
  String? bandLabel,
  CertificateKind kind = CertificateKind.unit,
  DateTime? date,
}) =>
    showPictureToShare(
      context,
      picture: CertificateCard(
        nickname: nickname,
        unitTitle: unitTitle,
        bandLabel: bandLabel,
        date: date ?? DateTime.now(),
        kind: kind,
      ),
      text: kind.message(nickname, unitTitle),
      file: 'buraq_certificate',
      shareKey: const Key('share_certificate'),
    );
