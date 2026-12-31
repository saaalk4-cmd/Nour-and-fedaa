import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';

/// مقاس الصورة واحد على كل هاتف، ونقاطها أكثر من شاشة من يستقبلها (1440×1800)،
/// فتكفي للطباعة أيضًا.
const _size = Size(320, 400), _dots = 4.5;

/// نافذة فيها [picture]: يراها ولي الأمر، ثم يرسلها صورةً مع [text] لمن يحب.
/// تُفتح من صفحات ولي الأمر فقط، لا من شاشات الطفل.
Future<void> showPictureToShare(
  BuildContext context, {
  required Widget picture,
  required String text,
  required String file,
  required Key shareKey,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _ShareWindow(
          picture: picture, text: text, file: file, shareKey: shareKey),
    );

class _ShareWindow extends StatefulWidget {
  const _ShareWindow(
      {required this.picture,
      required this.text,
      required this.file,
      required this.shareKey});

  final Widget picture;
  final String text;
  final String file;
  final Key shareKey;

  @override
  State<_ShareWindow> createState() => _ShareWindowState();
}

class _ShareWindowState extends State<_ShareWindow> {
  final _picture = GlobalKey();

  /// تُجهَّز الصورة: قد تأخذ ثانية على هاتف بطيء، فلا تُطلب مرتين.
  bool _busy = false;

  /// ما منع إرسالها.
  String? _why;

  /// من لمس «مشاركة» فور فتح النافذة: ما فيها من صور لم يظهر كله بعد.
  Future<void> _whole() async {
    final waiting = <Future<void>>[];
    void find(Element e) {
      if (e.widget case Image(:final image)) {
        waiting.add(precacheImage(image, e));
      }
      e.visitChildren(find);
    }

    _picture.currentContext!.visitChildElements(find);
    await Future.wait(waiting);
    await WidgetsBinding.instance.endOfFrame;
  }

  Future<XFile> _draw() async {
    final box =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: _dots);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/${widget.file}.png');
    await file.writeAsBytes(png!.buffer.asUint8List());
    return XFile(file.path, mimeType: 'image/png');
  }

  Future<void> _share() async {
    setState(() {
      _busy = true;
      _why = null;
    });
    try {
      if (await isWithTheChild(
          ProviderScope.containerOf(context, listen: false))) {
        _why = takeItBackFirst;
        return;
      }
      await _whole();
      if (!mounted) return; // أُغلقت النافذة قبلها
      final file = await _draw();
      if (!mounted) return;
      await SharePlus.instance
          .share(ShareParams(files: [file], text: widget.text));
    } catch (e) {
      _why = e is FileSystemException
          ? 'لا مكان للصورة على الهاتف. أفرغ قليلًا من ذاكرته، ثم حاول '
              'مرة أخرى'
          : 'تعذّرت المشاركة، حاول مرة أخرى';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        insetPadding: const EdgeInsets.all(24),
        contentPadding: const EdgeInsets.all(16),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                // زواياها مدوّرة هنا فقط: الصورة المرسلة تملأ مستطيلها، فلا تسودّ
                // زواياها في برامج المحادثة.
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: RepaintBoundary(
                      key: _picture,
                      child: SizedBox.fromSize(
                          size: _size, child: widget.picture)),
                ),
              ),
            ),
            if (_why case final why?) ...[
              const SizedBox(height: 12),
              SizedBox(width: _size.width, child: Said(why)),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إغلاق')),
          FilledButton.icon(
            key: widget.shareKey,
            icon: const Icon(Icons.share),
            label: const Text('مشاركة'),
            onPressed: _busy ? null : _share,
          ),
        ],
      );
}

/// ورق ما يُرسل نهارًا: ضوء الصباح، والزخرفة نفسها التي في سماء الليل.
class GiftPaper extends StatelessWidget {
  const GiftPaper({super.key, required this.child});

  final Widget child;

  /// اسم الطفل عليه: طوبي أغمق من لون التطبيق، فيُقرأ حتى أسفل الورق.
  static const name = Color(0xFFB85431);

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFCF4), AppColors.cream, Color(0xFFF6E3BE)],
          ),
        ),
        child: CustomPaint(painter: const _Octagrams(), child: child),
      );
}

class _Octagrams extends CustomPainter {
  const _Octagrams();

  @override
  void paint(Canvas canvas, Size size) =>
      paintOctagrams(canvas, size, AppColors.gold.withValues(alpha: 0.18));

  @override
  bool shouldRepaint(_Octagrams old) => false;
}
