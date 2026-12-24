import 'dart:async';

import 'package:buraq/core/feedback/sfx.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_phone_audio.dart';

/// المشغّل يسأل الهاتف مع كل لقطة عن موضع المقطع، فيرسم التطبيق بلا توقف ما دام
/// يظن أن الصوت جارٍ. هنا لا يبقى شيء يعمل، فلا تُستهلك البطارية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> real([int ms = 30]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// لا أحد ينتظر اللقطة التالية ليعمل شيئًا.
  void atRest(String when) =>
      expect(SchedulerBinding.instance.transientCallbackCount, 0, reason: when);

  test('short sounds leave nothing running', () async {
    final phone = FakePhoneAudio();
    Sfx.silent = false;
    addTearDown(() => Sfx.silent = true);
    for (final s in SfxSound.values) {
      await Sfx.play(s);
      atRest('$s');
    }
    expect(phone.players, hasLength(SfxSound.values.length));
    expect(phone.asked, 0);
    await real(200);
    expect(phone.asked, 0);
  });

  test('touching buttons never silences the reciter', () async {
    final phone = FakePhoneAudio();
    Sfx.silent = false;
    addTearDown(() => Sfx.silent = true);
    var ended = false;
    unawaited(AudioQuranPlayer()
        .playAll(['https://x/1.mp3']).then((_) => ended = true));
    await real();
    final reciter = phone.players.single;
    expect(phone.sounding, {reciter});
    for (final s in SfxSound.values) {
      await Sfx.play(s);
    }
    expect(phone.sounding, contains(reciter));
    expect(phone.sounding.length, 1 + SfxSound.values.length);
    phone.finish(reciter);
    await real();
    expect(ended, isTrue);
  });

  test('a recitation asks for no frames, playing or not', () async {
    final phone = FakePhoneAudio();
    final ayahs = <int>[];
    var ended = false;
    unawaited(AudioQuranPlayer().playAll(['https://x/1.mp3', 'https://x/2.mp3'],
        onAyah: ayahs.add).then((_) => ended = true));
    await real();
    expect(ayahs, [0]);
    atRest('الآية تُتلى');
    phone.finish();
    await real();
    expect(ayahs, [0, 1]);
    phone.finish();
    await real();
    expect(ended, isTrue);
    atRest('انتهت التلاوة');
  });

  test("the child's own recording asks for no frames", () async {
    final phone = FakePhoneAudio();
    var ended = false;
    unawaited(FileClipPlayer().play('a.m4a').then((_) => ended = true));
    await real();
    expect(phone.players, hasLength(1));
    atRest('التسجيل يُسمَع');
    phone.finish();
    await real();
    expect(ended, isTrue);
  });

  group('the narrator', () {
    setUp(() => AssetLessonAudio.silent = false);
    tearDown(() => AssetLessonAudio.silent = true);

    for (final (how, end) in [
      ('ends', (FakePhoneAudio p, AssetLessonAudio _) => p.finish()),
      ('breaks', (FakePhoneAudio p, AssetLessonAudio _) => p.fail()),
      ('is stopped', (FakePhoneAudio _, AssetLessonAudio a) => a.stop()),
    ]) {
      test('says where it is until it $how, without asking for frames',
          () async {
        final phone = FakePhoneAudio();
        final audio = AssetLessonAudio();
        final at = <Duration>[];
        final sub = audio.position.listen(at.add);
        addTearDown(sub.cancel);
        var ended = false;
        unawaited(
            audio.playAsset('assets/sfx/tap.wav').then((_) => ended = true));
        await real(400);
        expect(ended, isFalse);
        // الكلمة تتلوّن مع صوتها: عشر مرات في الثانية على الأقل.
        expect(at.length, greaterThan(4));
        atRest('الراوي يقرأ');
        end(phone, audio);
        await real();
        expect(ended, isTrue);
        final asked = phone.asked;
        await real(300);
        expect(phone.asked, asked);
      });
    }
  });
}
