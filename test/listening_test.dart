import 'dart:async';
import 'dart:io';

import 'package:buraq/core/feedback/one_voice.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/listening.dart';
import 'package:buraq/domain/story.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_service/listening_service.dart';

import 'helpers/fake_listening.dart';
import 'helpers/fake_phone_audio.dart';

/// سور وهمية من آيتين. [lost] لا تصل: لا إنترنت.
class _Source extends Fake implements CachingQuranSource {
  final lost = <int>{};

  @override
  Future<Surah?> saved(int n) async => lost.contains(n) ? null : surah(n);

  @override
  Future<Surah> surah(int n) async {
    if (lost.contains(n)) throw const SocketException('offline');
    return Surah(number: n, name: '$n', ayahs: [
      for (var i = 1; i <= 2; i++)
        Ayah(
            number: i, numberInSurah: i, text: '-', audioUrl: 'https://x/$n-$i')
    ]);
  }
}

class _Cache extends Fake implements AyahAudioCache {
  final early = <String>[];

  /// آيات لا تصل، وآيات على الهاتف من قبل.
  final lost = <String>{};
  final saved = <String>{};

  /// إنترنت بطيء: لا تصل آية قبل أن يكتمل.
  Completer<void>? slow;

  /// لا مكان على الهاتف لما يُحمَّل قبل موعده.
  bool full = false;

  @override
  Future<String> ready(String url) async {
    await slow?.future;
    return lost.contains(url) ? throw const SocketException('offline') : url;
  }

  @override
  Future<int> prefetch(Iterable<String> urls,
      {int lanes = 1, bool Function()? keepGoing}) async {
    if (full) throw const FileSystemException('no space');
    early.addAll(urls);
    return 0;
  }

  @override
  Future<bool> hasAll(Iterable<String> urls) async =>
      urls.every(saved.contains);
}

const _story = Story(
  id: 's',
  title: 'السلحفاة',
  icon: '🐢',
  bands: {AgeBand.atfal},
  sourceType: 'general',
  sourceNote: '-',
  contentVerified: true,
  audioLicense: '-',
  scenes: [
    StoryScene(emoji: '🐢', narration: '-', audio: 'assets/sfx/tap.wav'),
    StoryScene(
        emoji: '🌊',
        narration: '-',
        audio: 'assets/sfx/star.wav',
        ayah: AyahRef(7, 1, 1)),
    StoryScene(emoji: '🌙', narration: '-', audio: 'assets/sfx/pop.wav'),
  ],
  endAudio: 'assets/sfx/step.wav',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const surahs = [
    SurahPiece(110, 'النصر'),
    SurahPiece(112, 'الإخلاص'),
    SurahPiece(114, 'الناس'),
  ];

  late FakePhoneAudio phone;
  late FakeListeningService service;
  late _Source quran;
  late _Cache cache;
  late DateTime now;
  late ProviderContainer box;

  setUp(() {
    phone = FakePhoneAudio();
    service = FakeListeningService();
    quran = _Source();
    cache = _Cache();
    now = DateTime(2026, 12, 24, 21);
    AssetLessonAudio.silent = false;
    box = ProviderContainer(overrides: [
      quranSourceProvider.overrideWithValue(quran),
      ayahAudioCacheProvider.overrideWithValue(cache),
      listeningServiceProvider.overrideWithValue(service),
      listeningClockProvider.overrideWithValue(() => now),
    ])
      ..listen(listeningProvider, (_, __) {});
  });
  tearDown(() {
    box.dispose();
    AssetLessonAudio.silent = true;
    OneVoice.show();
    expect(OneVoice.overnight.value, isFalse);
  });

  Listening state() => box.read(listeningProvider);
  ListeningPlayer corner() => box.read(listeningProvider.notifier);

  Future<void> real([int ms = 30]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// ما يُسمع الآن، بعد أن يبدأ.
  Future<String> heard() async {
    for (var i = 0; i < 100 && phone.sounding.length != 1; i++) {
      await real(10);
    }
    expect(phone.sounding, hasLength(1));
    return phone.opened.last.split('/').last;
  }

  /// ينتهي المقطع الجاري، ويُنتظر ما بعده.
  Future<void> finish() async {
    phone.finish(phone.sounding.single);
    await real();
  }

  test('one surah follows another until the time is over, never cut short',
      () async {
    unawaited(corner().play(surahs, stopAfter: const Duration(minutes: 30)));
    expect(await heard(), '110-1');
    expect(state().step, ListeningStep.playing);
    expect(state().now!.title, 'سورة النصر');
    expect(state().until, DateTime(2026, 12, 24, 21, 30));
    await finish();
    expect(await heard(), '110-2');
    await finish();
    expect(await heard(), '112-1');
    expect(state().now!.title, 'سورة الإخلاص');
    // انتهى الوقت في وسطها: تكمل إلى آخرها، ولا تبدأ غيرها.
    now = DateTime(2026, 12, 24, 21, 31);
    await finish();
    expect(await heard(), '112-2');
    await finish();
    expect(phone.sounding, isEmpty);
    expect(state().step, ListeningStep.ended);
    expect(phone.opened, hasLength(4));
    expect(service.log, ['▶ سورة النصر', '▶ سورة الإخلاص', 'انتهى']);
    expect(OneVoice.overnight.value, isFalse);
  });

  test('a phone with no room for them still plays the surahs', () async {
    cache.full = true;
    unawaited(corner().play(surahs));
    expect(await heard(), '110-1');
    await finish();
    expect(await heard(), '110-2');
    await finish();
    expect(await heard(), '112-1');
  });

  test('a short list starts over', () async {
    unawaited(corner().play(surahs, at: 2));
    expect(await heard(), '114-1');
    await finish();
    await heard();
    await finish();
    expect(await heard(), '110-1');
    expect(state().at, 0);
  });

  test('how much of a surah was heard', () async {
    unawaited(corner().play(surahs));
    await heard();
    expect(state().heard, 0);
    await finish();
    await heard();
    expect(state().heard, 0.5);
    await finish();
    await heard();
    expect(state().heard, 0);
  });

  test('it says when the sound is still on its way', () async {
    cache.slow = Completer();
    unawaited(corner().play(surahs));
    await real();
    expect(state().waiting, isTrue);
    cache.slow!.complete();
    await heard();
    expect(state().waiting, isFalse);
    // والقصة على الهاتف، فلا انتظار.
    unawaited(corner().play(const [StoryPiece(_story)]));
    await heard();
    expect(state().waiting, isFalse);
  });

  test('one surah again and again, for the child who is learning it', () async {
    corner().repeat(true);
    unawaited(corner().play(surahs));
    for (var i = 0; i < 2; i++) {
      expect(await heard(), '110-1');
      await finish();
      expect(await heard(), '110-2');
      await finish();
    }
    await heard();
    // «التالي» يذهب إلى ما بعدها، ويكرّرها هي.
    corner().next();
    await real();
    expect(await heard(), '112-1');
    expect(state().repeat, isTrue);
    await finish();
    await heard();
    corner().repeat(false);
    await finish();
    expect(await heard(), '114-1');
  });

  test('a repeated surah that does not come lets the next one be heard',
      () async {
    quran.lost.add(110);
    cache.saved.addAll(['https://x/112-1', 'https://x/112-2']);
    corner().repeat(true);
    unawaited(corner().play(surahs));
    expect(await heard(), '112-1');
  });

  test('a story: the narrator, then the ayahs of the scene, then its end',
      () async {
    unawaited(corner().play(const [StoryPiece(_story)]));
    final all = <String>[];
    for (var i = 0; i < 5; i++) {
      all.add(await heard());
      expect(state().now!.title, 'السلحفاة');
      if (i == 4) now = now.add(const Duration(hours: 1));
      await finish();
    }
    expect(all, ['tap.wav', 'star.wav', '7-1', 'pop.wav', 'step.wav']);
    expect(state().step, ListeningStep.ended);
    // تصل آياتها قبل موعدها.
    expect(cache.early, contains('https://x/7-1'));
  });

  test('without internet the story goes on without its ayahs', () async {
    quran.lost.add(7);
    unawaited(corner().play(const [StoryPiece(_story)]));
    for (final clip in ['tap.wav', 'star.wav', 'pop.wav', 'step.wav']) {
      expect(await heard(), clip);
      await finish();
    }
    expect(state().step, ListeningStep.playing);
  });

  test('without internet it goes to the next surah saved on the phone',
      () async {
    quran.lost.add(110);
    cache
      ..lost.add('https://x/112-1')
      ..saved.addAll(['https://x/114-1', 'https://x/114-2']);
    unawaited(corner().play(surahs));
    expect(await heard(), '114-1');
    expect(state().now!.title, 'سورة الناس');
  });

  test('without internet a story is always there', () async {
    quran.lost.addAll([110, 112, 114]);
    unawaited(corner().play(const [...surahs, StoryPiece(_story)]));
    expect(await heard(), 'tap.wav');
  });

  test('nothing to hear: it says so, and does not try for ever', () async {
    quran.lost.addAll([110, 112, 114]);
    await corner().play(surahs);
    expect(state().step, ListeningStep.failed);
    expect(phone.opened, isEmpty);
    expect(service.log.last, 'انتهى');
    expect(OneVoice.overnight.value, isFalse);
  });

  test('a surah that breaks off in the middle is not a reason to stop',
      () async {
    cache.lost.add('https://x/110-2');
    cache.saved.addAll(['https://x/112-1', 'https://x/112-2']);
    unawaited(corner().play(surahs));
    await heard();
    await finish();
    expect(await heard(), '112-1');
  });

  test('it goes on with the screen off', () async {
    unawaited(corner().play(surahs));
    await heard();
    OneVoice.hide();
    await real();
    await finish();
    expect(await heard(), '110-2');
    await finish();
    expect(await heard(), '112-1');
  });

  test('the buttons on the lock screen do what the screen does', () async {
    OneVoice.hide();
    unawaited(corner().play(surahs));
    await heard();
    service.press(ListeningButton.pause);
    await real();
    expect(phone.sounding, isEmpty);
    expect(state().step, ListeningStep.paused);
    expect(service.log.last, '⏸ سورة النصر');
    // ضغطة ثانية لا تغيّر شيئًا.
    service.press(ListeningButton.pause);
    await real();
    expect(service.log, hasLength(2));
    service.press(ListeningButton.play);
    expect(await heard(), '110-1');
    expect(phone.opened, hasLength(1));
    expect(state().step, ListeningStep.playing);
    expect(service.log.last, '▶ سورة النصر');
    service.press(ListeningButton.play);
    await real();
    expect(service.log, hasLength(3));
    service.press(ListeningButton.next);
    await real();
    expect(await heard(), '112-1');
    service.press(ListeningButton.stop);
    await real();
    expect(phone.sounding, isEmpty);
    expect(state().step, ListeningStep.ready);
    expect(service.log.last, 'انتهى');
    // لا شيء يُسمع بعدها، ولا يُكتب.
    final before = service.log.length;
    service.press(ListeningButton.play);
    service.press(ListeningButton.pause);
    service.press(ListeningButton.next);
    await real();
    expect(phone.sounding, isEmpty);
    expect(service.log, hasLength(before));
  });

  test('paused between two ayahs, the next one waits', () async {
    unawaited(corner().play(surahs));
    await heard();
    corner().pause();
    phone.finish(phone.players.last);
    await real();
    expect(phone.sounding, isEmpty);
    corner().resume();
    expect(await heard(), '110-1');
    await finish();
    corner().pause();
    await real();
    expect(phone.sounding, isEmpty);
    corner().resume();
    expect(await heard(), '110-2');
  });

  test('a long pause ends it', () async {
    final before = ListeningPlayer.patience;
    addTearDown(() => ListeningPlayer.patience = before);
    ListeningPlayer.patience = const Duration(milliseconds: 60);
    unawaited(corner().play(surahs));
    await heard();
    corner().pause();
    await real();
    corner().resume();
    await real(80);
    // وقفة قصيرة لا تنهيه.
    expect(state().step, ListeningStep.playing);
    corner().pause();
    await real(80);
    expect(state().step, ListeningStep.ready);
    expect(service.log.last, 'انتهى');
    expect(OneVoice.overnight.value, isFalse);
  });

  test('another surah chosen while paused is heard at once', () async {
    unawaited(corner().play(surahs));
    await heard();
    corner().pause();
    await real();
    unawaited(corner().play(surahs, at: 1));
    expect(await heard(), '112-1');
    expect(state().step, ListeningStep.playing);
    // وتوقّف الأولى لا يحرّك الثانية.
    await real();
    expect(state().now!.title, 'سورة الإخلاص');
    expect(phone.opened, hasLength(2));
  });

  test('the parents change their mind about the time', () async {
    unawaited(corner().play(surahs));
    await heard();
    expect(state().until, DateTime(2026, 12, 24, 21, 30));
    now = DateTime(2026, 12, 24, 21, 10);
    corner().stopAfter(const Duration(minutes: 45));
    final later = DateTime(2026, 12, 24, 21, 55);
    expect(state().until, later);
    await finish();
    await heard();
    await finish();
    // مضى الوقت القديم، وما زال في الجديد بقية.
    now = DateTime(2026, 12, 24, 21, 35);
    await heard();
    await finish();
    await heard();
    await finish();
    expect(await heard(), '114-1');
    expect(state().until, later);
    now = DateTime(2026, 12, 24, 21, 10);
    corner().stopAfter(const Duration(minutes: 15));
    expect(state().until, DateTime(2026, 12, 24, 21, 25));
    // انتهى الوقت الجديد قبل القديم: هذه آخر سورة.
    now = DateTime(2026, 12, 24, 21, 26);
    await finish();
    await heard();
    await finish();
    expect(state().step, ListeningStep.ended);
    // ولا وقت لما لا يُسمع.
    corner()
      ..stop()
      ..stopAfter(const Duration(minutes: 45));
    expect(state().until, isNull);
  });

  test('leaving the corner ends the sound and its notification', () async {
    unawaited(corner().play(surahs));
    await heard();
    box.dispose();
    await real();
    expect(phone.sounding, isEmpty);
    expect(service.log.last, 'انتهى');
    expect(OneVoice.overnight.value, isFalse);
    box = ProviderContainer();
  });

  test('a phone that refuses the service still plays', () async {
    service.broken = true;
    unawaited(corner().play(surahs));
    expect(await heard(), '110-1');
  });

  group('what follows what the child chose:', () {
    StoryPiece story(String title) => StoryPiece(Story(
        id: title,
        title: title,
        icon: '🌙',
        bands: const {AgeBand.atfal},
        sourceType: 'general',
        sourceNote: '-',
        contentVerified: true,
        scenes: const []));
    final shelf = ListeningShelf(
        surahs: surahs,
        stories: [story('أ'), story('ب'), story('ج')],
        today: 112);
    List<String> titles(List<Piece> queue) => [for (final p in queue) p.title];

    test('a surah, then the surahs after it, then from the first', () {
      final (queue, at) = shelf.from(surahs[1]);
      expect(queue, surahs);
      expect(at, 1);
    });

    test('a story, then the stories after it, then the surahs', () {
      final (queue, at) = shelf.from(shelf.stories[1]);
      expect(titles(queue),
          ['ب', 'ج', 'سورة النصر', 'سورة الإخلاص', 'سورة الناس']);
      expect(at, 0);
    });

    test('nothing chosen: the surah of today, or the first there is', () {
      expect(shelf.first, surahs[1]);
      expect(const ListeningShelf(surahs: surahs).first, surahs[0]);
      // سورة اليوم ليست في سوره: يبدأ من أولها.
      expect(const ListeningShelf(surahs: surahs, today: 87).first, surahs[0]);
      expect(ListeningShelf(stories: shelf.stories).first, shelf.stories[0]);
      expect(const ListeningShelf().first, isNull);
    });
  });

  test('it does not ask Android for the sound: the service asks once for all',
      () async {
    unawaited(corner().play(const [StoryPiece(_story), ...surahs]));
    await heard();
    await finish();
    await heard();
    await finish();
    expect(await heard(), '7-1');
    expect(phone.players, hasLength(2));
    expect(phone.players.every(phone.shares), isTrue);
  });
}
