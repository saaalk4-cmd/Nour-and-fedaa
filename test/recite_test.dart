import 'dart:async';
import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/db/app_database.dart';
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
import 'package:go_router/go_router.dart';

import 'helpers/app_font.dart';
import 'helpers/full_disk.dart';

/// مخزن في الذاكرة: بلا ملفات حقيقية داخل اختبار الواجهة.
class _MemStore extends RecitationStore {
  final files = <String>{};
  final ratings = <String, int>{};

  /// هاتف امتلأت مساحته فلا يُفتح مجلد التسجيلات.
  bool broken = false;

  @override
  Future<String> pathFor(int childId, int surah, int ayah) async =>
      'c$childId/s${surah}_a$ayah.m4a';
  @override
  Future<Map<int, Set<int>>> recorded(int childId) async {
    if (broken) throw const FileSystemException('no space');
    final out = <int, Set<int>>{};
    for (final f in files) {
      final m = RegExp('c$childId/s(\\d+)_a(\\d+)').firstMatch(f);
      if (m == null) continue;
      (out[int.parse(m[1]!)] ??= {}).add(int.parse(m[2]!));
    }
    return out;
  }

  /// ما وصل من آخر محاولة، ولم يأخذ مكان القديم بعد.
  bool heard = false;

  /// امتلأ الهاتف: لا يكتمل عليه تسجيل.
  bool full = false;

  @override
  Future<bool> hasRoom() async => !full;
  @override
  Future<String> newPath(int childId) async => 'new';
  @override
  Future<bool> keep(int childId, int surah, int ayah) async {
    if (full || !heard) return false;
    heard = false;
    ratings.remove(await pathFor(childId, surah, ayah));
    return files.add(await pathFor(childId, surah, ayah)) || true;
  }

  @override
  Future<Map<int, int>> stars(int childId, int surah) async => {
        for (var a = 1; a <= 4; a++)
          if (ratings['c$childId/s${surah}_a$a.m4a'] case final n?) a: n,
      };
  @override
  Future<void> rate(int childId, int surah, int ayah, int stars) async =>
      ratings[await pathFor(childId, surah, ayah)] = stars;
}

class _FakeRecorder implements VoiceRecorder {
  _FakeRecorder(this.store, {this.allowed = true});
  final _MemStore store;
  final bool allowed;

  /// الميكروفون عند تطبيق آخر (مكالمة مثلًا).
  bool busy = false;

  /// هاتف يتأخر في فتح الميكروفون.
  Completer<void>? slow;

  /// أوقفه الطفل قبل أن يصل منه صوت.
  bool silent = false;
  int starts = 0;
  int recordings = 0;

  @override
  Future<bool> hasPermission() async => allowed;
  @override
  Future<void> start(String path) async {
    if (busy) throw Exception('busy');
    starts++;
    await slow?.future;
  }

  @override
  Future<void> stop() async {
    store.heard = !silent;
    recordings++;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeClips implements ClipPlayer {
  final played = <String>[];
  int stops = 0;

  /// تسجيل طويل لا ينتهي حتى يُوقَف أو يقول الاختبار إنه انتهى ([finish]).
  bool long = false;
  Completer<void> _clip = Completer();

  @override
  Future<void> play(String path) async {
    played.add(path);
    if (long) await (_clip = Completer()).future;
  }

  void finish() => _clip.complete();

  @override
  Future<void> stop() async {
    stops++;
    if (!_clip.isCompleted) _clip.complete();
  }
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

final _surah = Surah(number: 112, name: 'سورة الإخلاص', ayahs: [
  for (var i = 1; i <= 4; i++)
    Ayah(number: i, numberInSurah: i, text: 'آية $i', audioUrl: 'u$i'),
]);

void main() {
  late Directory tmp;
  setUpAll(loadAppFont);
  setUp(() => tmp = Directory.systemTemp.createTempSync('recite'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('ratings and recordings stay per child, and deletion clears them',
      () async {
    final store = RecitationStore(baseDir: () async => tmp);
    expect(await store.recorded(1), isEmpty);
    await File(await store.pathFor(1, 112, 1)).writeAsBytes([1]);
    await File(await store.pathFor(1, 112, 2)).writeAsBytes([1]);
    await store.rate(1, 112, 1, 5);
    await store.rate(1, 12, 1, 2);
    expect(await store.stars(1, 112), {1: 3});
    expect(await store.stars(2, 112), isEmpty);
    expect(await store.recorded(1), {
      112: {1, 2}
    });
    await store.deleteAll();
    expect(await store.recorded(1), isEmpty);
  });

  group('a try', () {
    late RecitationStore store;
    Future<List<int>> old() async =>
        File(await store.pathFor(1, 112, 1)).readAsBytes();
    setUp(() async {
      store = RecitationStore(baseDir: () async => tmp);
      await File(await store.pathFor(1, 112, 1)).writeAsBytes([1]);
      await store.rate(1, 112, 1, 2);
      await store.rate(1, 112, 2, 3);
    });

    Future<void> hear(String voice) async =>
        File(await store.newPath(1)).writeAsString(voice);

    test('takes the place of the last recording and its stars', () async {
      await hear('ftyp..mdat..moov..');
      expect(await store.keep(1, 112, 1), isTrue);
      expect(await old(), hasLength(18));
      expect(await store.stars(1, 112), {2: 3});
      // لا يبقى منه شيء لآية أخرى.
      expect(await store.keep(1, 112, 2), isFalse);
      expect(await store.recorded(1), {
        112: {1}
      });
    });

    test('that did not end well leaves them', () async {
      expect(await store.keep(1, 112, 1), isFalse, reason: 'لم يبدأ');
      await hear('');
      expect(await store.keep(1, 112, 1), isFalse, reason: 'بلا صوت');
      await hear('ftyp..mdat..');
      expect(await store.keep(1, 112, 1), isFalse, reason: 'انقطع في وسطه');
      expect(await old(), [1]);
      expect(await store.stars(1, 112), {1: 2, 2: 3});
      expect(await store.recorded(1), {
        112: {1}
      });
    });

    test('never takes what the page before it left behind', () async {
      await hear('ftyp..mdat..moov..'); // خرج الطفل وهو يسجّل آية أخرى
      await store.newPath(1); // ثم أوقف هذه قبل أن يصل منها صوت
      expect(await store.keep(1, 112, 1), isFalse);
      expect(await old(), [1]);
    });

    test('for stars finds no room, and the others stay', () async {
      expect(await store.hasRoom(), isTrue);
      final told = AppDatabase.instance.notSaved.value;
      await IOOverrides.runWithIOOverrides(() async {
        expect(await store.hasRoom(), isFalse);
        await store.rate(1, 112, 3, 3);
      }, FullDisk());
      expect(AppDatabase.instance.notSaved.value, told + 1);
      expect(await store.stars(1, 112), {1: 2, 2: 3});
    });
  });

  test('a recording that never got a voice does not count', () async {
    final store = RecitationStore(baseDir: () async => tmp);
    await File(await store.pathFor(1, 112, 1)).writeAsBytes(const []);
    await File(await store.pathFor(1, 112, 3)).writeAsBytes([1]);
    expect(await store.recorded(1), {
      112: {3}
    });
  });

  Future<void> io(WidgetTester t, Future<void> Function() f) async {
    await f();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  late _MemStore mem;

  /// [recorded]: آيات سورة الإخلاص التي سجّلها الطفل من قبل.
  Future<(_FakeRecorder, _FakeClips, _FakeQuran)> show(WidgetTester t,
      {bool allowed = true,
      bool broken = false,
      Set<int> recorded = const {},
      ThemeData? theme}) async {
    mem = _MemStore()
      ..broken = broken
      ..files.addAll([for (final a in recorded) 'c7/s112_a$a.m4a']);
    final rec = _FakeRecorder(mem, allowed: allowed);
    final clips = _FakeClips();
    final quran = _FakeQuran();
    await t.pumpWidget(ProviderScope(
      overrides: [
        selectedChildProvider.overrideWith((_) async => _kid),
        surahProvider.overrideWith((_, __) async => _surah),
        recitationStoreProvider.overrideWithValue(mem),
        voiceRecorderProvider.overrideWith((_) => rec),
        clipPlayerProvider.overrideWith((_) => clips),
        quranPlayerProvider.overrideWithValue(quran),
      ],
      child: MaterialApp(
        theme: theme,
        home: const Directionality(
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

  testWidgets('a full phone says so, and leaves the last recording', (t) async {
    final (rec, _, _) = await show(t);
    final record = find.byKey(const Key('recite_record'));
    final full = find.byKey(const Key('recite_full'));
    await io(t, () => t.tap(record));
    await io(t, () => t.tap(record));
    await io(t, () => t.tap(find.byKey(const Key('recite_star_2'))));
    // امتلأ والطفل يسجّل، أو قبل أن يبدأ.
    for (final before in [false, true]) {
      mem.full = true;
      rec.busy = before;
      await io(t, () => t.tap(record));
      if (!before) await io(t, () => t.tap(record));
      expect(full, findsOneWidget, reason: 'قبل البدء: $before');
      expect(find.text('سجّل'), findsOneWidget);
      expect((mem.files.length, mem.ratings.values.single), (1, 2));
      mem.full = false;
      rec.busy = false;
      await io(t, () => t.tap(record));
      expect(full, findsNothing);
      rec.silent = true;
      await io(t, () => t.tap(record));
      expect(find.byKey(const Key('recite_silent')), findsOneWidget);
      expect(mem.ratings.values, [2]);
      rec.silent = false;
    }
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

  Finder key(String k) => find.byKey(Key(k));
  String counter(WidgetTester t) => t.widget<Text>(key('recite_counter')).data!;
  Future<void> slide(WidgetTester t) async {
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester t, String k) async {
    await t.tap(key(k));
    await slide(t);
  }

  Future<void> swipeOn(WidgetTester t) async {
    await t.fling(key('recite_pages'), const Offset(400, 0), 1200);
    await slide(t);
  }

  testWidgets('it opens at the first ayah the child has not recorded',
      (t) async {
    await show(t, recorded: {1, 2, 4});
    expect(counter(t), 'الآية 3 من 4');
    expect(find.textContaining('آية 3 ﴿3﴾'), findsOneWidget);
  });

  testWidgets('it opens too when the recordings cannot be read', (t) async {
    final (_, _, quran) = await show(t, broken: true);
    expect(counter(t), 'الآية 1 من 4');
    await tap(t, 'recite_reciter');
    expect(quran.played, ['u1']);
  });

  testWidgets('a surah recorded whole opens at its beginning', (t) async {
    await show(t, recorded: {1, 2, 3, 4});
    expect(counter(t), 'الآية 1 من 4');
    expect(find.text('كيف كانت تلاوتك؟'), findsOneWidget);
  });

  testWidgets('buttons lead to the next ayah and back', (t) async {
    await show(t);
    await tap(t, 'recite_prev');
    expect(counter(t), 'الآية 1 من 4');
    await tap(t, 'recite_next');
    expect(counter(t), 'الآية 2 من 4');
    expect(find.textContaining('آية 2 ﴿2﴾'), findsOneWidget);
    await tap(t, 'recite_next');
    await tap(t, 'recite_next');
    expect(counter(t), 'الآية 4 من 4');
    await tap(t, 'recite_next');
    expect(counter(t), 'الآية 4 من 4');
    await tap(t, 'recite_prev');
    expect(counter(t), 'الآية 3 من 4');
  });

  testWidgets('no touch turns the page while the child is recording',
      (t) async {
    final (rec, _, _) = await show(t);
    await swipeOn(t);
    expect(counter(t), 'الآية 2 من 4');
    await tap(t, 'recite_record');
    expect(find.textContaining('أسمعك'), findsOneWidget);
    await swipeOn(t);
    await tap(t, 'recite_next');
    await tap(t, 'recite_prev');
    expect(counter(t), 'الآية 2 من 4');
    expect(rec.recordings, 0);
    await tap(t, 'recite_record');
    expect(rec.recordings, 1);
    await tap(t, 'recite_next');
    expect(counter(t), 'الآية 3 من 4');
  });

  testWidgets('turning the page quiets the reciter, and the next can start',
      (t) async {
    final (_, _, quran) = await show(t);
    quran.sound = Completer()..complete();
    await tap(t, 'recite_reciter');
    await tap(t, 'recite_next');
    expect(quran.stops, 1);
    expect(find.text('القارئ'), findsOneWidget);
    await tap(t, 'recite_reciter');
    expect(quran.played, ['u1', 'u2']);
    expect(find.text('إيقاف'), findsOneWidget);
  });

  testWidgets('the last ayah does not send the child to a next one', (t) async {
    await show(t, recorded: {1, 2, 3});
    await tap(t, 'recite_record');
    await tap(t, 'recite_record');
    await t.ensureVisible(key('recite_star_3'));
    await tap(t, 'recite_star_3');
    final words = t.widget<Text>(key('recite_feedback')).data!;
    expect(words, startsWith('ما شاء الله!'));
    expect(words, isNot(contains('التالية')));
  });

  group('the whole surah in the voice of the child', () {
    testWidgets('is offered once every ayah is recorded', (t) async {
      await show(t, recorded: {1, 2, 3});
      expect(key('recite_all'), findsNothing);
      await tap(t, 'recite_record');
      await tap(t, 'recite_record');
      expect(key('recite_all'), findsOneWidget);
    });

    testWidgets('plays from the first ayah, and the pages follow', (t) async {
      final (_, clips, _) = await show(t, recorded: {1, 2, 3, 4});
      await tap(t, 'recite_next');
      clips.long = true;
      await tap(t, 'recite_all');
      for (var a = 1; a <= 4; a++) {
        expect(clips.played, [for (var i = 1; i <= a; i++) 'c7/s112_a$i.m4a']);
        expect(counter(t), 'الآية $a من 4');
        expect(find.text('إيقاف'), findsOneWidget);
        clips.finish();
        await slide(t);
      }
      expect(clips.played, hasLength(4));
      expect(find.text('إيقاف'), findsNothing);
      // عادت الأزرار كما كانت.
      await tap(t, 'recite_playback');
      expect(clips.played.last, 'c7/s112_a4.m4a');
    });

    testWidgets('stops at a second touch, and nothing else plays meanwhile',
        (t) async {
      final (rec, clips, quran) = await show(t, recorded: {1, 2, 3, 4});
      clips.long = true;
      await tap(t, 'recite_all');
      clips.finish();
      await slide(t);
      for (final b in ['record', 'reciter', 'playback', 'next', 'prev']) {
        await tap(t, 'recite_$b');
      }
      await swipeOn(t);
      expect(rec.starts + quran.played.length, 0);
      expect(clips.played, hasLength(2));
      expect(counter(t), 'الآية 2 من 4');
      await tap(t, 'recite_all');
      expect(clips.stops, 1);
      expect(clips.played, hasLength(2));
      expect(counter(t), 'الآية 2 من 4');
      await tap(t, 'recite_record');
      expect(rec.starts, 1);
    });

    testWidgets('goes quiet when the child leaves', (t) async {
      final (_, clips, _) = await show(t, recorded: {1, 2, 3, 4});
      clips.long = true;
      await tap(t, 'recite_all');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      expect(clips.stops, 1);
      expect(clips.played, hasLength(1));
    });

    testWidgets('waits while the reciter or the microphone is on', (t) async {
      final (_, clips, quran) = await show(t, recorded: {1, 2, 3, 4});
      quran.sound = Completer()..complete();
      await tap(t, 'recite_reciter');
      await tap(t, 'recite_all');
      expect(clips.played, isEmpty);
      await tap(t, 'recite_reciter');
      await tap(t, 'recite_record');
      await tap(t, 'recite_all');
      expect(clips.played, isEmpty);
    });
  });

  testWidgets('a small phone shows the stars above the buttons', (t) async {
    t.view.physicalSize = const Size(360, 592);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await show(t, recorded: {1, 2, 3, 4}, theme: AppTheme.light());
    expect(key('recite_all'), findsOneWidget);
    await tap(t, 'recite_star_3');
    expect(t.getRect(key('recite_feedback')).bottom,
        lessThanOrEqualTo(t.getRect(key('recite_pages')).bottom));
    expect(key('more_below'), findsNothing);

    // شاشة أقصر: سهم يقول إن تحتها باقيًا.
    t.view.physicalSize = const Size(360, 480);
    await slide(t);
    expect(key('more_below'), findsOneWidget);
  });

  testWidgets('the list shows what the child has just recorded', (t) async {
    final mem = _MemStore();
    final router = GoRouter(initialLocation: '/recite', routes: [
      GoRoute(path: '/recite', builder: (_, __) => const ReciteSurahsScreen()),
      GoRoute(
          path: '/recite/:surah',
          builder: (_, __) => const ReciteScreen(surah: 112)),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      overrides: [
        selectedChildProvider.overrideWith((_) async => _kid),
        reciteSurahsProvider.overrideWith(
            (_, __) async => [(surah: 112, title: 'سورة الإخلاص')]),
        surahProvider.overrideWith((_, __) async => _surah),
        recitationStoreProvider.overrideWithValue(mem),
        voiceRecorderProvider.overrideWith((_) => _FakeRecorder(mem)),
        clipPlayerProvider.overrideWith((_) => _FakeClips()),
        quranPlayerProvider.overrideWithValue(_FakeQuran()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    ));
    await slide(t);
    expect(find.textContaining('1'), findsNothing);
    await tap(t, 'recite_surah_112');
    await tap(t, 'recite_record');
    await tap(t, 'recite_record');
    router.pop();
    await slide(t);
    expect(find.textContaining('1'), findsOneWidget);
  });
}
