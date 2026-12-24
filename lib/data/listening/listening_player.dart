import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:listening_service/listening_service.dart';

import '../../core/feedback/one_voice.dart';
import '../../core/feedback/quiet_player.dart';
import '../../domain/listening.dart';
import '../../domain/story.dart';
import '../lesson_audio.dart';
import '../providers.dart';
import '../quran/ayah_audio_cache.dart';
import '../quran/quran_download.dart';
import '../quran/quran_player.dart';
import '../quran/quran_source.dart';

enum ListeningStep {
  /// لم يبدأ، أو أوقفه صاحبه.
  ready,
  playing,
  paused,

  /// انتهى وقته.
  ended,

  /// لا إنترنت، ولا شيء محفوظ على الهاتف.
  failed,
}

/// حال «ركن الاستماع» الآن.
class Listening {
  const Listening({
    this.queue = const [],
    this.at = 0,
    this.step = ListeningStep.ready,
    this.waiting = false,
    this.heard = 0,
    this.repeat = false,
    this.stopAfter = const Duration(minutes: 30),
    this.until,
  });

  /// ما يُسمع بالترتيب، ثم يعود من أوله.
  final List<Piece> queue;
  final int at;
  final ListeningStep step;

  /// بدأت السورة ولم يصل صوتها بعد: تُنزَّل أول مرة.
  final bool waiting;

  /// ما سُمع من السورة أو القصة الجارية، من 0 إلى 1.
  final double heard;

  /// تُعاد السورة الجارية ولا يبدأ غيرها، لمن يحفظها.
  final bool repeat;

  /// اختيار الأهل: يتوقف وحده بعد هذه المدة.
  final Duration stopAfter;

  /// ساعة التوقف. تكمل السورة أو القصة الجارية إلى آخرها، ولا يبدأ غيرها.
  final DateTime? until;

  Piece? get now => queue.isEmpty ? null : queue[at];
  bool get running =>
      step == ListeningStep.playing || step == ListeningStep.paused;

  Listening copyWith({
    ListeningStep? step,
    bool? waiting,
    double? heard,
    bool? repeat,
    Duration? stopAfter,
    DateTime? until,
  }) =>
      Listening(
        queue: queue,
        at: at,
        step: step ?? this.step,
        waiting: waiting ?? this.waiting,
        heard: heard ?? this.heard,
        repeat: repeat ?? this.repeat,
        stopAfter: stopAfter ?? this.stopAfter,
        until: until ?? this.until,
      );
}

/// مشغّل لا يطلب الصوت من أندرويد: تطلبه الخدمة مرة واحدة، فلا يعود صوت تطبيق
/// آخر بين آية وآية، ويعرف التطبيق حين تقطعه مكالمة.
AudioPlayer _nightPlayer() => quietPlayer()
  ..setAudioContext(AudioContext(
          android:
              const AudioContextAndroid(audioFocus: AndroidAudioFocus.none)))
      .ignore();

/// «ركن الاستماع»: يُسمع والشاشة مطفأة، وينتهي وحده. ومن خرج من شاشته سكت.
class ListeningPlayer extends AutoDisposeNotifier<Listening> {
  /// كل تشغيل أو إيقاف جديد ينهي ما قبله.
  int _run = 0;

  /// انقطعت السورة الجارية لأن صوت آية تعذّر.
  bool _broke = false;

  late ListeningService _service;
  late QuranSource _source;
  late AudioQuranPlayer _quran;
  late AssetLessonAudio _voice;
  late AyahAudioCache _sounds;

  /// وقفة أطول منها إيقاف.
  static var patience = const Duration(minutes: 10);
  Timer? _waiting;

  @override
  Listening build() {
    _service = ref.watch(listeningServiceProvider);
    _source = ref.watch(quranSourceProvider);
    _sounds = ref.watch(ayahAudioCacheProvider);
    _quran = AudioQuranPlayer(
        cache: _sounds, onFailed: () => _broke = true, player: _nightPlayer());
    _voice = AssetLessonAudio(player: _nightPlayer());
    final buttons = _service.buttons.listen(_pressed);
    ref.onDispose(() {
      buttons.cancel();
      _silence();
    });
    return const Listening();
  }

  void _pressed(ListeningButton button) {
    if (!state.running) return;
    switch (button) {
      case ListeningButton.play:
        resume();
      case ListeningButton.pause:
        pause();
      case ListeningButton.next:
        next();
      case ListeningButton.stop:
        stop();
    }
  }

  Future<void> play(List<Piece> queue, {int at = 0, Duration? stopAfter}) {
    final time = stopAfter ?? state.stopAfter;
    return _go(queue, at, time, ref.read(listeningClockProvider)().add(time));
  }

  void next() => _go(state.queue, (state.at + 1) % state.queue.length,
      state.stopAfter, state.until!);

  Future<void> _go(
      List<Piece> queue, int first, Duration stopAfter, DateTime until) async {
    _hush();
    final run = _run;
    OneVoice.overnight.value = true;
    int? at = first;
    while (at != null) {
      state = Listening(
          queue: queue,
          at: at,
          step: ListeningStep.playing,
          waiting: true,
          repeat: state.repeat,
          stopAfter: stopAfter,
          until: until);
      _tellPhone();
      final after = (at + 1) % queue.length;
      unawaited(_fetch(queue[at], run)
          .then((_) => run == _run ? _fetch(queue[after], run) : null));
      final heard = await _hear(queue[at], run);
      if (run != _run) return;
      if (!ref.read(listeningClockProvider)().isBefore(until)) break;
      at = switch ((heard, state.repeat)) {
        (true, true) => at,
        (true, false) => after,
        (false, _) => await _saved(queue, after),
      };
      if (run != _run) return;
    }
    _silence();
    state = state.copyWith(
        step: at == null ? ListeningStep.failed : ListeningStep.ended);
  }

  void pause() {
    if (state.step != ListeningStep.playing) return;
    OneVoice.hold();
    state = state.copyWith(step: ListeningStep.paused);
    _tellPhone();
    _waiting = Timer(patience, stop);
  }

  void resume() {
    if (state.step != ListeningStep.paused) return;
    _waiting?.cancel();
    state = state.copyWith(step: ListeningStep.playing);
    _tellPhone();
    OneVoice.letGo();
  }

  void stop() {
    _silence();
    state = Listening(
        queue: state.queue,
        at: state.at,
        repeat: state.repeat,
        stopAfter: state.stopAfter);
  }

  void repeat(bool on) => state = state.copyWith(repeat: on);

  /// يتوقف وحده بعد [time] من الآن.
  void stopAfter(Duration time) => state = state.copyWith(
      stopAfter: time,
      until:
          state.running ? ref.read(listeningClockProvider)().add(time) : null);

  /// ينهي ما يُسمع، ويبقى الركن مفتوحًا لما بعده.
  void _hush() {
    _run++;
    _waiting?.cancel();
    _quran.stop().ignore();
    _voice.stop().ignore();
    OneVoice.letGo();
  }

  void _silence() {
    _hush();
    OneVoice.overnight.value = false;
    _service.hide().catchError(_noService);
  }

  void _tellPhone() => _service
      .show(
          title: state.now!.title, playing: state.step == ListeningStep.playing)
      .catchError(_noService);

  /// هاتف بلا الخدمة: يُسمع والتطبيق على الشاشة.
  static void _noService(Object e) => debugPrint('listening service: $e');

  /// يُسمعها كلها. ويعيد false إن تعذّر صوتها.
  Future<bool> _hear(Piece piece, int run) async {
    switch (piece) {
      case SurahPiece():
        final urls = await _urls(piece);
        if (urls.isEmpty || run != _run) return false;
        _broke = false;
        await _quran.playAll(urls, onAyah: (i) => _heard(i / urls.length));
        return !_broke;
      case StoryPiece(:final story):
        final parts = story.scenes.length + 1;
        for (final (i, scene) in story.scenes.indexed) {
          _heard(i / parts);
          if (scene.audio case final clip?) await _voice.playAsset(clip);
          if (run != _run) return true;
          if (scene.ayah case final at?) {
            final urls = await _ayahs(at);
            if (run != _run) return true;
            await _quran.playAll(urls);
            if (run != _run) return true;
          }
        }
        _heard((parts - 1) / parts);
        if (story.endAudio case final clip?) await _voice.playAsset(clip);
        return true;
    }
  }

  void _heard(double part) =>
      state = state.copyWith(heard: part, waiting: false);

  /// روابط آيات القصة أو السورة. فارغة إن تعذّر الوصول إليها.
  Future<List<String>> _urls(Piece piece) async {
    try {
      return switch (piece) {
        SurahPiece(:final surah) => (await _source.surah(surah)).recitation,
        StoryPiece(:final story) => [
            for (final scene in story.scenes)
              if (scene.ayah case final at?) ...await _ayahs(at),
          ],
      };
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> _ayahs(AyahRef at) async {
    try {
      return [
        for (final a in (await _source.surah(at.surah)).ayahs)
          if (a.numberInSurah >= at.from && a.numberInSurah <= at.to)
            a.audioUrl,
      ];
    } catch (_) {
      return const []; // لا إنترنت: تكمل القصة بلا آياتها
    }
  }

  /// يحمّل ما سيُسمع قبل موعده.
  Future<void> _fetch(Piece piece, int run) async {
    final urls = await _urls(piece);
    if (run == _run) {
      await _sounds.prefetch(urls, keepGoing: () => run == _run);
    }
  }

  /// أول ما يُسمع بلا إنترنت من [from] فصاعدًا (null = لا شيء).
  Future<int?> _saved(List<Piece> queue, int from) async {
    for (var i = 0; i < queue.length; i++) {
      final at = (from + i) % queue.length;
      if (switch (queue[at]) {
        SurahPiece(:final surah) => await surahOnPhone(_source, _sounds, surah),
        StoryPiece() => true,
      }) {
        return at;
      }
    }
    return null;
  }
}

final listeningServiceProvider =
    Provider<ListeningService>((_) => AndroidListeningService());

/// ساعة الهاتف (تُثبَّت في الاختبارات).
final listeningClockProvider =
    Provider<DateTime Function()>((_) => DateTime.now);

final listeningProvider =
    NotifierProvider.autoDispose<ListeningPlayer, Listening>(
        ListeningPlayer.new);
