import 'dart:async';

import 'package:buraq/core/feedback/one_voice.dart';
import 'package:buraq/core/feedback/sfx.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_phone_audio.dart';

/// الأصوات الطويلة على هاتف كأندرويد: صوت واحد في كل مرة، ولا صوت لتطبيق غادره
/// الطفل، ويكمل من موضعه حين يعود.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePhoneAudio phone;
  setUp(() {
    phone = FakePhoneAudio();
    AssetLessonAudio.silent = false;
  });
  tearDown(() {
    OneVoice.show();
    OneVoice.letGo();
    OneVoice.overnight.value = false;
    AssetLessonAudio.silent = true;
  });

  Future<void> real([int ms = 30]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// ينتظر حتى يُسمع صوت واحد (أول مقطع من ملفات التطبيق يتأخر قليلًا).
  Future<void> heard() async {
    for (var i = 0; i < 100 && phone.sounding.length != 1; i++) {
      await real(10);
    }
    expect(phone.sounding, hasLength(1));
  }

  /// كل من له صوت طويل: كيف يبدأ وكيف يُوقَف.
  final voices =
      <String, (Future<void> Function(), Future<void> Function()) Function()>{
    'the reciter': () {
      final p = AudioQuranPlayer();
      return (() => p.playAll(['https://x/1.mp3']), p.stop);
    },
    'the narrator': () {
      final p = AssetLessonAudio();
      return (() => p.playAsset('assets/sfx/tap.wav'), p.stop);
    },
    "the child's own recording": () {
      final p = FileClipPlayer();
      return (() => p.play('a.m4a'), p.stop);
    },
  };

  for (final MapEntry(key: first, value: a) in voices.entries) {
    for (final MapEntry(key: second, value: b) in voices.entries) {
      if (first == second) continue;
      test('$second takes over from $first', () async {
        var ended = false, done = false;
        unawaited(a().$1().then((_) => ended = true));
        await heard();
        unawaited(b().$1().then((_) => done = true));
        await real();
        // من سكت انتهى انتظاره، فلا يبقى زره معلّقًا.
        expect(ended, isTrue);
        await heard();
        expect(phone.sounding, {phone.players.last});
        expect(OneVoice.busy.value, isTrue);
        expect(done, isFalse);
        phone.finish();
        await real();
        expect(done, isTrue);
        expect(OneVoice.busy.value, isFalse);
      });
    }

    test('$first waits while the app is away, and goes on from there',
        () async {
      var ended = false;
      unawaited(a().$1().then((_) => ended = true));
      await heard();
      expect(OneVoice.busy.value, isTrue);
      OneVoice.hide();
      await real();
      expect(phone.sounding, isEmpty);
      expect(ended, isFalse);
      OneVoice.show();
      await heard();
      expect(phone.opened, hasLength(1));
      phone.finish();
      await real();
      expect(ended, isTrue);
    });

    test('$first started again is still the one that waits', () async {
      final (play, _) = a();
      var ended = false;
      unawaited(play().then((_) => ended = true));
      await heard();
      unawaited(play());
      await real();
      expect(ended, isTrue);
      await heard();
      OneVoice.hide();
      await real();
      expect(phone.sounding, isEmpty);
      OneVoice.show();
      await heard();
      phone.finish();
      await real();
      expect(OneVoice.busy.value, isFalse);
    });

    test('$first asked for right after it was stopped is heard', () async {
      phone.lag = const Duration(milliseconds: 20);
      final (play, stop) = a();
      unawaited(play());
      await heard();
      unawaited(stop());
      unawaited(play());
      await real();
      await heard();
    });

    test('$first does not start while the app is away', () async {
      OneVoice.hide();
      var ended = false;
      unawaited(a().$1().then((_) => ended = true));
      await real();
      expect(phone.sounding, isEmpty);
      // أندرويد يعلن المغادرة مرتين: «مخفي» ثم «متوقف».
      OneVoice.hide();
      // ثم لمحة، وغادر من جديد.
      OneVoice.show();
      OneVoice.hide();
      await real();
      expect(phone.sounding, isEmpty);
      expect(ended, isFalse);
      OneVoice.show();
      await heard();
      phone.finish();
      await real();
      expect(ended, isTrue);
    });

    test('$first stopped while the app is away stays silent', () async {
      for (final before in [true, false]) {
        final (play, stop) = a();
        if (!before) OneVoice.hide();
        var ended = false;
        unawaited(play().then((_) => ended = true));
        if (before) {
          await heard();
          OneVoice.hide();
        }
        await real();
        await stop();
        await real();
        expect(ended, isTrue, reason: 'بدأ قبل المغادرة: $before');
        OneVoice.show();
        await real();
        expect(phone.sounding, isEmpty, reason: 'بدأ قبل المغادرة: $before');
        expect(OneVoice.busy.value, isFalse);
      }
    });

    test('$first that breaks is over', () async {
      var ended = false;
      unawaited(a().$1().then((_) => ended = true));
      await heard();
      phone.fail();
      await real();
      expect(ended, isTrue);
      expect(OneVoice.busy.value, isFalse);
    });

    test('$first that has ended is not heard again', () async {
      unawaited(a().$1());
      await heard();
      phone.finish();
      await real();
      OneVoice.hide();
      OneVoice.show();
      await real();
      expect(phone.sounding, isEmpty);
      expect(OneVoice.busy.value, isFalse);
    });
  }

  test('the microphone rests while the app is away', () async {
    final mic = MicRecorder();
    addTearDown(mic.dispose);
    await mic.start('a.m4a');
    expect(phone.recording, isTrue);
    expect(OneVoice.busy.value, isTrue);
    OneVoice.hide();
    await real();
    expect(phone.recording, isFalse);
    OneVoice.show();
    await real();
    expect(phone.recording, isTrue);
    await mic.stop();
    expect(OneVoice.busy.value, isFalse);
    OneVoice.hide();
    OneVoice.show();
    await real();
    expect(phone.recording, isFalse);
  });

  test('a microphone that will not start is not a voice', () async {
    phone.micBusy = true;
    final mic = MicRecorder();
    addTearDown(mic.dispose);
    await expectLater(mic.start('a.m4a'), throwsA(isA<PlatformException>()));
    expect(OneVoice.busy.value, isFalse);
  });

  test('the microphone never records the reciter', () async {
    var ended = false;
    unawaited(AudioQuranPlayer()
        .playAll(['https://x/1.mp3']).then((_) => ended = true));
    await heard();
    final mic = MicRecorder();
    addTearDown(mic.dispose);
    await mic.start('a.m4a');
    await real();
    expect(ended, isTrue);
    expect(phone.sounding, isEmpty);
    await mic.stop();
  });

  for (final MapEntry(key: name, value: voice) in voices.entries) {
    test('$name goes on with the screen off when the family asked for that',
        () async {
      OneVoice.overnight.value = true;
      unawaited(voice().$1());
      await heard();
      OneVoice.hide();
      await real();
      expect(phone.sounding, hasLength(1));
      OneVoice.show();
      await real();
      expect(phone.sounding, hasLength(1));
      // ومن غيره: يقف مع مغادرة التطبيق كعادته، ولو تغيّر الأمر وهو بعيد.
      OneVoice.hide();
      OneVoice.overnight.value = false;
      await real();
      expect(phone.sounding, isEmpty);
      OneVoice.show();
      await heard();
    });

    test('$name on hold is silent until it is let go, wherever the app is',
        () async {
      OneVoice.overnight.value = true;
      var ended = false;
      unawaited(voice().$1().then((_) => ended = true));
      await heard();
      OneVoice.hold();
      await real();
      expect(phone.sounding, isEmpty);
      // إطفاء الشاشة وإضاءتها لا يعيدان صوتًا أوقفه صاحبه.
      OneVoice.hide();
      OneVoice.show();
      await real();
      expect(phone.sounding, isEmpty);
      expect(ended, isFalse);
      OneVoice.hide();
      OneVoice.letGo();
      await heard();
      expect(phone.opened, hasLength(1));
      phone.finish();
      await real();
      expect(ended, isTrue);
    });

    test('$name asked for while on hold starts when it is let go', () async {
      OneVoice.hold();
      unawaited(voice().$1());
      await real();
      expect(phone.sounding, isEmpty);
      OneVoice.letGo();
      await heard();
    });
  }

  test('no short sound comes from an app that is away', () async {
    Sfx.silent = false;
    addTearDown(() => Sfx.silent = true);
    OneVoice.hide();
    await Sfx.play(SfxSound.star);
    // ولا من «ركن الاستماع» والشاشة مطفأة.
    OneVoice.overnight.value = true;
    await Sfx.play(SfxSound.star);
    expect(phone.sounding, isEmpty);
    OneVoice.show();
    await Sfx.play(SfxSound.star);
    expect(phone.sounding, hasLength(1));
  });
}
