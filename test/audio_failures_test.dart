import 'dart:async';

import 'package:buraq/app.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/fake_audio.dart';

/// هاتف بلا إنترنت، ولم تُحفظ عليه تلاوة.
class _Offline extends Fake implements AyahAudioCache {
  @override
  Future<String> ready(String url) async => throw TimeoutException(url);
}

/// الهاتف قد يعجز عن مقطع صوت في أوله أو في وسطه: لا يعلق الطفل، ويعرف السبب.
void main() {
  group('a lesson clip', () {
    setUp(() => AssetLessonAudio.silent = false);
    tearDown(() => AssetLessonAudio.silent = true);

    test('that breaks in the middle lets the child go on', () async {
      final audio = FakeAudio();
      var ended = false;
      unawaited(AssetLessonAudio(player: audio)
          .playAsset('assets/audio/x.mp3')
          .then((_) => ended = true));
      await settle();
      expect(audio.played, ['audio/x.mp3']);
      expect(ended, isFalse);
      audio.fail();
      await settle();
      expect(ended, isTrue);
    });
  });

  group("the child's own recording", () {
    test('ends when it ends', () async {
      final audio = FakeAudio();
      var ended = false;
      unawaited(FileClipPlayer(player: audio)
          .play('a.m4a')
          .then((_) => ended = true));
      await settle();
      expect(ended, isFalse);
      audio.finish();
      await settle();
      expect(ended, isTrue);
    });

    test('that will not play gives the buttons back', () async {
      final audio = FakeAudio()..broken.add('a.m4a');
      await FileClipPlayer(player: audio).play('a.m4a');
      audio.fail();
      await settle();
    });
  });

  group('a recitation that does not arrive', () {
    Future<void> lose(WidgetTester t, {required int birthYear}) async {
      final box = ProviderContainer(overrides: [
        ayahAudioCacheProvider.overrideWithValue(_Offline()),
        routerProvider.overrideWithValue(GoRouter(routes: [
          GoRoute(
              path: '/',
              builder: (_, __) => const Scaffold(body: Text('الدرس')))
        ])),
        selectedChildProvider.overrideWith((_) async => Child(
            id: 1,
            nickname: 'نجمة',
            avatar: 'star',
            birthYear: birthYear,
            birthMonth: 1)),
      ]);
      addTearDown(box.dispose);
      await box.read(selectedChildProvider.future);
      await t.pumpWidget(UncontrolledProviderScope(
        container: box,
        child: const BuraqApp(),
      ));
      await t.pump();
      expect(find.text('الدرس'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      await box.read(quranPlayerProvider).playAll(['https://a/1.mp3']);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    const why = 'تعذّر تشغيل التلاوة، تأكد من الاتصال بالإنترنت';

    testWidgets('is explained wherever the child is', (t) async {
      await lose(t, birthYear: DateTime.now().year - 9);
      expect(find.text(why), findsOneWidget);
    });

    testWidgets('is a picture for a toddler, read out by the phone', (t) async {
      final semantics = t.ensureSemantics();
      await lose(t, birthYear: DateTime.now().year - 3);
      expect(find.text(why), findsNothing);
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
      expect(find.bySemanticsLabel(why), findsOneWidget);
      semantics.dispose();
    });
  });
}
