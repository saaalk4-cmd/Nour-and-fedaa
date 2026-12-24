import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// هاتف أندرويد وهمي تحت مشغّل الصوت الحقيقي (audioplayers): يجهّز كل مقطع فورًا
/// ويبدأه، والاختبار ينهيه أو يعطّله.
///
/// وكأندرويد (WrappedPlayer.kt): من طلب الصوت (audio focus) سكت من كان معه، ولا
/// يُبلَّغ التطبيق، ولا ينتهي مقطعٌ سكت. ومن أُوقف أو انتهى لا يكمل، ومن وقف
/// مؤقتًا يكمل. والميكروفون (record) كذلك.
class FakePhoneAudio {
  FakePhoneAudio() {
    _answer('xyz.luan/audioplayers.global', (_) => null);
    _answer('xyz.luan/audioplayers.global/events', (_) => null);
    _answer('plugins.flutter.io/path_provider', (_) => _temp.path);
    _answer('xyz.luan/audioplayers', (call) {
      final id = (call.arguments as Map)['playerId'] as String;
      switch (call.method) {
        case 'create':
          players.add(id);
          _answer('$_events$id', (_) => null);
        case 'setAudioContext':
          _mixes[id] = (call.arguments as Map)['audioFocus'] == 0;
        case 'resume' when _loaded.contains(id):
          if (!(_mixes[id] ?? false)) {
            sounding.removeWhere((other) => !(_mixes[other] ?? false));
          }
          sounding.add(id);
        case 'pause':
          sounding.remove(id);
        case 'stop' || 'release' || 'dispose':
          sounding.remove(id);
          _loaded.remove(id);
          return _after(lag, () {});
        case 'setSourceUrl':
          opened.add((call.arguments as Map)['url'] as String);
          sounding.remove(id);
          _loaded.add(id);
          return _after(
              lag * 2,
              () => _send(
                  id,
                  _codec.encodeSuccessEnvelope(
                      {'event': 'audio.onPrepared', 'value': true})));
        case 'getCurrentPosition':
          return asked++ * 10;
      }
      return null;
    });
    _answer('com.llfbandit.record/messages', (call) {
      switch (call.method) {
        case 'create':
          final id = (call.arguments as Map)['recorderId'] as String;
          _answer('com.llfbandit.record/events/$id', (_) => null);
        case 'start' when micBusy:
          throw PlatformException(code: 'record');
        case 'start' || 'resume':
          recording = true;
        case 'pause' || 'stop' || 'dispose':
          recording = false;
      }
      return null;
    });
    addTearDown(() {
      for (final name in _answered) {
        _phone.setMockMethodCallHandler(MethodChannel(name), null);
      }
      _temp.deleteSync(recursive: true);
    });
  }

  static const _events = 'xyz.luan/audioplayers/events/';
  static const _codec = StandardMethodCodec();
  static TestDefaultBinaryMessenger get _phone =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final _temp = Directory.systemTemp.createTempSync('buraq_audio');
  final _answered = <String>[];

  /// كل مشغّل أنشأه التطبيق، بترتيبها.
  final players = <String>[];

  /// ما يُسمع الآن.
  final sounding = <String>{};

  /// كل مقطع فُتح، بترتيبها.
  final opened = <String>[];

  /// الهاتف الحقيقي لا يردّ فورًا: يؤكد الإيقاف بعد هذه المدة، ويجهّز المقطع بعد
  /// ضعفها.
  Duration lag = Duration.zero;

  /// الميكروفون عند تطبيق آخر (مكالمة مثلًا)، فلا يبدأ التسجيل.
  bool micBusy = false;

  /// الميكروفون يسجّل الآن.
  bool recording = false;

  /// من عنده مقطع جاهز ليكمله.
  final _loaded = <String>{};

  /// من لا يطلب الصوت لنفسه: يُسمع مع غيره. (مشغّلات اللمس تبقى بين الاختبارات.)
  static final _mixes = <String, bool>{};

  /// هذا المشغّل لا يطلب الصوت لنفسه.
  bool shares(String player) => _mixes[player] ?? false;

  /// كم مرة سُئل الهاتف: أين وصل المقطع؟
  int asked = 0;

  /// وصل [player] (آخر مشغّل) إلى آخر مقطعه، إن كان يُسمع. الأصوات القصيرة
  /// (SoundPool) لا يعلن أندرويد نهايتها.
  void finish([String? player]) {
    final id = player ?? players.last;
    if (!sounding.remove(id)) return;
    _loaded.remove(id);
    _send(id, _codec.encodeSuccessEnvelope({'event': 'audio.onComplete'}));
  }

  void fail() => _send(players.last,
      _codec.encodeErrorEnvelope(code: 'AndroidAudioError', message: 'broke'));

  Object? _after(Duration wait, void Function() what) {
    if (wait > Duration.zero) return Future<void>.delayed(wait, what);
    what();
    return null;
  }

  void _answer(String channel, Object? Function(MethodCall) how) {
    _answered.add(channel);
    _phone.setMockMethodCallHandler(
        MethodChannel(channel), (call) async => how(call));
  }

  void _send(String player, ByteData event) =>
      _phone.handlePlatformMessage('$_events$player', event, (_) {});
}
