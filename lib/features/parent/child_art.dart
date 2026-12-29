import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../../domain/coloring.dart';
import '../coloring/coloring_screens.dart' show PageArt;
import 'share_picture.dart';

/// صفحة من كتاب التلوين بألوان الطفل، في إطار يُعلَّق.
class FramedArt extends StatelessWidget {
  const FramedArt(
      {super.key,
      required this.page,
      required this.fills,
      required this.nickname});

  final ColoringPage page;
  final Map<int, int> fills;
  final String nickname;

  static const _small = TextStyle(
      color: AppColors.navy,
      fontSize: 16,
      height: 1.4,
      fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 4 / 5,
        child: GiftPaper(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.gold, width: 4),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: PageArt(page: page, fills: fills),
                    ),
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 288,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('بألوان $nickname',
                              style: const TextStyle(
                                  color: GiftPaper.name,
                                  fontSize: 25,
                                  height: 1.4,
                                  fontWeight: FontWeight.w800)),
                          // الصورة تنتقل من هاتف إلى آخر بلا كلامها، فاسم
                          // التطبيق عليها.
                          Row(
                            children: [
                              Expanded(child: Text(page.name, style: _small)),
                              const Text('تطبيق براق', style: _small),
                              const SizedBox(width: 8),
                              const BrandMark(width: 44),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// اللوحة كاملة، وزر المشاركة.
Future<void> showArt(
  BuildContext context, {
  required ColoringPage page,
  required Map<int, int> fills,
  required String nickname,
}) =>
    showPictureToShare(
      context,
      picture: FramedArt(page: page, fills: fills, nickname: nickname),
      text: 'لوحة «${page.name}» بألوان $nickname، من تطبيق براق 🎨',
      file: 'buraq_art',
      shareKey: const Key('share_art'),
    );
