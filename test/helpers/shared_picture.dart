/// ما يصل إلى نافذة المشاركة في الهاتف حين يلمس ولي الأمر «مشاركة».
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// صورة أُرسلت، والكلام الذي معها.
class SharedPicture {
  SharedPicture._(this.text, this.width, this.height, this._dots);

  final String? text;
  final int width;
  final int height;
  final ByteData _dots;

  /// هل يُرى ما خلف الصورة من زاوية من زواياها؟ تصير سوداء في برامج المحادثة.
  bool get seeThroughCorner => [
        for (final y in [0, height - 1])
          for (final x in [0, width - 1])
            _dots.getUint8((y * width + x) * 4 + 3)
      ].any((alpha) => alpha < 255);

  bool looksLike(SharedPicture other) =>
      listEquals(_dots.buffer.asUint8List(), other._dots.buffer.asUint8List());
}

/// يلمس [button]، ويعيد الصورة التي أعطاها التطبيق لنافذة المشاركة. والشاشة
/// تتحرك أثناء ذلك كما في الهاتف.
Future<SharedPicture> pictureSharedBy(WidgetTester t, Finder button) async {
  final messenger = t.binding.defaultBinaryMessenger;
  const share = MethodChannel('dev.fluttercommunity.plus/share');
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  final folder = Directory.systemTemp.createTempSync('buraq_share');
  Map<Object?, Object?>? sent;
  messenger.setMockMethodCallHandler(paths, (_) async => folder.path);
  messenger.setMockMethodCallHandler(share, (call) async {
    sent = call.arguments as Map<Object?, Object?>;
    return '';
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(paths, null);
    messenger.setMockMethodCallHandler(share, null);
    folder.deleteSync(recursive: true);
  });
  return (await t.runAsync(() async {
    await t.tap(button);
    for (var i = 0; i < 200 && sent == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await t.pump();
    }
    final file = (sent!['paths']! as List).single as String;
    final codec =
        await ui.instantiateImageCodec(await File(file).readAsBytes());
    final image = (await codec.getNextFrame()).image;
    return SharedPicture._(sent!['text'] as String?, image.width, image.height,
        (await image.toByteData())!);
  }))!;
}
