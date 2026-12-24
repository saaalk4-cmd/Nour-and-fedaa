import 'dart:async';
import 'dart:io';

import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/features/recite/recite_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// مخزن في الذاكرة: بلا ملفات حقيقية داخل اختبار الواجهة.
class _MemStore extends RecitationStore {
  final files = <String>{};
  final ratings = <String, int>{};

  @override
  Future<String> pathFor(int childId, int surah, int ayah) async =>
      'c$childId/s${surah}_a$ayah.m4a';
  @override
  Future<bool> has(int childId, int surah, int ayah) async =>
      files.contains(await pathFor(childId, surah, ayah));
  @override
  Future<int> stars(int childId, int surah, int ayah) async =>
      ratings[await pathFor(childId, surah, ayah)] ?? 0;
  @override
  Future<void> rate(int childId, int surah, int ayah, int stars) async =>
      ratings[await pathFor(childId, surah, ayah)] = stars;
  @override
  Future<void> clearRating(int childId, int surah, int ayah) async =>
      ratings.remove(await pathFor(childId, surah, ayah));
}

class _FakeRecorder implements VoiceRecorder {
  _FakeRecorder(this.store, {this.allowed = true});
  final _MemStore store;
  final bool allowed;

  /// الميكروفون عند تطبيق آخر (مكالمة مثلًا).
  bool busy = false;

  /// هاتف يتأخر في فتح الميكروفون.
  Completer<void>? slow;
  String? _path;
  int starts = 0;
  int recordings = 0;

  @override
  Future<bool> hasPermission() async => allowed;
  @override
  Future<void> start(String path) async {
    if (busy) throw Exception('busy');
    starts++;
    _path = path;
    await slow?.future;
  }

  @override
  Future<void> stop() async {
    store.files.add(_path!);
    recordings++;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeClips implements ClipPlayer {
  final played = <String>[];
  int stops = 0;

  /// تسجيل طويل لا ينتهي حتى يُوقَف.
  bool long = false;

  @override
  Future<void> play(String path) async {
    played.add(path);
    if (long) await Completer<void>().future;
  }

  @override
  Future<void> stop() async => stops++;
}

class _FakeQuran implements QuranPlayer {
  final played = <String>[];
  int stops = 0;

  /// تلاوة طويلة: يصل صوتها مع [sound]، ثم تبقى حتى تُوقَف.
  Completer<void>? sound;
  Completer<void> _halt = Completer();

  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    played.addAll(urls);
    if (sound == null) return;
    final halt = _halt = Completer();
    await Future.any([sound!.future, halt.future]);
    if (halt.isCompleted) return;
    onAyah?.call(0);
    await halt.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (!_halt.isCompleted) _halt.complete();
  }
}

const _kid = Child(
    id: 7, nickname: 'نجمة', avatar: 'star', birthYear: 2019, birthMonth: 1);

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('recite'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('ratings and recordings stay per child, and deletion clears them',
      () async {
    final store = RecitationStore(baseDir: () async => tmp);
    expect(await store.has(1, 112, 1), isFalse);
    await File(await store.pathFor(1, 112, 1)).writeAsBytes([1]);
    await File(await store.pathFor(1, 112, 2)).writeAsBytes([1]);
    await store.rate(1, 112, 1, 5);
    expect(await store.stars(1, 112, 1), 3);
    expect(await store.stars(2, 112, 1), 0);
    expect(await store.recordedPerSurah(1), {112: 2});
    await store.clearRating(1, 112, 1);
    expect(await store.stars(1, 112, 1), 0);
    await store.deleteAll();
    expect(await store.has(1, 112, 1), isFalse);
  });

  Future<void> io(WidgetTester t, Future<void> Function() f) async {
    await f();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  late _MemStore mem;

  Future<(_FakeRecorder, _FakeClips, _FakeQuran)> show(WidgetTester t,
      {bool allowed = true}) async {
    mem = _MemStore();
    final rec = _FakeRecorder(mem, allowed: allowed);
    final clips = _FakeClips();
    final quran = _FakeQuran();
    final surah = Surah(number: 112, name: 'سورة الإخلاص', ayahs: [
      for (var i = 1; i <= 4; i++)
        Ayah(number: i, numberInSurah: i, text: 'آية $i', audioUrl: 'u$i'),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        selectedChildProvider.overrideWith((_) async => _kid),
        surahProvider.overrideWith((_, __) async => surah),
        recitationStoreProvider.overrideWithValue(mem),
        voiceRecorderProvider.overrideWith((_) => rec),
        clipPlayerProvider.overrideWith((_) => clips),
        quranPlayerProvider.overrideWithValue(quran),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: ReciteScreen(surah: 112)),
      ),
    ));
    await io(t, () async {});
    return (rec, clips, quran);
  }

  testWidgets('listen, record, hear yourself, then rate', (t) async {
    final (rec, clips, quran) = await show(t);
    expect(find.textContaining('آية 1 ﴿1﴾'), findsOneWidget);

    await io(t, () => t.tap(find.byKey(const Key('recite_reciter'))));
    expect(quran.played, ['u1']);

    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    expect(find.text('إيقاف'), findsOneWidget);
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    expect(rec.recordings, 1);

    await io(t, () => t.tap(find.byKey(const Key('recite_playback'))));
    expect(clips.played.single, endsWith('c7/s112_a1.m4a'));

    await io(t, () => t.tap(find.byKey(const Key('recite_star_3'))));
    expect(find.byKey(const Key('recite_feedback')), findsOneWidget);
    expect(mem.ratings['c7/s112_a1.m4a'], 3);
  });

  testWidgets('the reciter can be stopped, and says when his voice is late',
      (t) async {
    final (rec, _, quran) = await show(t);
    final reciter = find.byKey(const Key('recite_reciter'));
    final ring = find.byKey(const Key('sound_ring'));
    quran.sound = Completer();
    await t.tap(reciter);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('القارئ'), findsNothing);
    expect(ring, findsNothing);
    await t.pump(const Duration(milliseconds: 600));
    expect(ring, findsOneWidget);
    quran.sound!.complete();
    await t.pump();
    await t.pump();
    expect(ring, findsNothing);
    // لا يسجّل والقارئ يتلو، فلا يدخل صوته في التسجيل.
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    expect(find.textContaining('أسمعك'), findsNothing);

    await io(t, () => t.tap(reciter));
    expect(quran.stops, 1);
    expect(find.text('القارئ'), findsOneWidget);
    expect(quran.played, ['u1']);
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    expect(rec.recordings, 1);
  });

  testWidgets('the reciter goes quiet when the child leaves', (t) async {
    final (_, _, quran) = await show(t);
    quran.sound = Completer()..complete();
    await io(t, () => t.tap(find.byKey(const Key('recite_reciter'))));
    expect(quran.stops, 0);
    await t.pumpWidget(const SizedBox());
    expect(quran.stops, 1);
  });

  testWidgets("so does the child's own voice", (t) async {
    final (_, clips, _) = await show(t);
    clips.long = true;
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    await io(t, () => t.tap(find.byKey(const Key('recite_playback'))));
    expect(clips.played, hasLength(1));
    expect(clips.stops, 0);
    await t.pumpWidget(const SizedBox());
    expect(clips.stops, 1);
  });

  testWidgets('without the microphone it explains instead of failing',
      (t) async {
    final (rec, _, _) = await show(t, allowed: false);
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    expect(find.byKey(const Key('recite_denied')), findsOneWidget);
    expect(rec.recordings, 0);
  });

  testWidgets('a microphone in use elsewhere is explained, and can be retried',
      (t) async {
    final (rec, _, _) = await show(t);
    final record = find.byKey(const Key('recite_record'));
    final busy = find.byKey(const Key('recite_busy'));
    rec.busy = true;
    await io(t, () => t.tap(record));
    expect(busy, findsOneWidget);
    expect(find.text('سجّل'), findsOneWidget);

    rec.busy = false;
    await io(t, () => t.tap(record));
    expect(busy, findsNothing);
    expect(find.textContaining('أسمعك'), findsOneWidget);
    await io(t, () => t.tap(record));
    expect(rec.recordings, 1);
    expect(busy, findsNothing);
  });

  testWidgets('leaving while the microphone opens closes it', (t) async {
    final (rec, _, _) = await show(t);
    rec.slow = Completer();
    await io(t, () => t.tap(find.byKey(const Key('recite_record'))));
    await t.pumpWidget(const SizedBox());
    expect(rec.recordings, 0);
    rec.slow!.complete();
    await t.pump();
    expect(rec.recordings, 1);
  });

  testWidgets('while the microphone opens, no other touch starts a sound',
      (t) async {
    final (rec, clips, quran) = await show(t);
    final record = find.byKey(const Key('recite_record'));
    await io(t, () => t.tap(record));
    await io(t, () => t.tap(record));
    rec.slow = Completer();
    for (final b in ['record', 'record', 'reciter', 'playback']) {
      await io(t, () => t.tap(find.byKey(Key('recite_$b'))));
    }
    rec.slow!.complete();
    await io(t, () async {});
    expect(rec.starts, 2);
    expect(quran.played, isEmpty);
    expect(clips.played, isEmpty);
    expect(find.textContaining('أسمعك'), findsOneWidget);
  });

  testWidgets('a try that never started keeps the stars of the last recording',
      (t) async {
    final (rec, _, _) = await show(t);
    final record = find.byKey(const Key('recite_record'));
    await io(t, () => t.tap(record));
    await io(t, () => t.tap(record));
    await io(t, () => t.tap(find.byKey(const Key('recite_star_2'))));
    rec.busy = true;
    await io(t, () => t.tap(record));
    expect(mem.ratings.values, [2]);
  });
}
