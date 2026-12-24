import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/lesson/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

List<Map<String, dynamic>> _fixture(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>();

class _FakeSource implements QuranSource {
  @override
  Future<Surah> surah(int n) async =>
      parseSurah(n, _fixture(n), fatiha: n == 1 ? null : _fixture(1));
}

class _FakePlayer implements QuranPlayer {
  final played = <String>[];
  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    for (var i = 0; i < urls.length; i++) {
      for (var r = 0; r < repeatEach; r++) {
        onAyah?.call(i);
        played.add(urls[i]);
      }
    }
  }

  @override
  Future<void> stop() async {}
}

void main() {
  cacheTests();
  group('parseSurah', () {
    test('Al-Ikhlas: basmala separated, taken from the source, 4 ayahs', () {
      final s = parseSurah(112, _fixture(112), fatiha: _fixture(1));
      final f = parseSurah(1, _fixture(1));
      expect(s.ayahs.length, 4);
      expect(s.basmala, isNotNull);
      expect(s.basmala!.text, f.ayahs.first.text);
      expect(s.ayahs.first.text.startsWith(s.basmala!.text), isFalse);
      expect(s.basmala!.audioUrl, f.ayahs.first.audioUrl);
      expect(s.ayahs.every((a) => a.audioUrl.contains(kQuranReciter)), isTrue);
    });

    test('Al-Fatiha: no separate basmala, invisible BOM removed', () {
      final f = parseSurah(1, _fixture(1));
      expect(f.basmala, isNull);
      expect(f.ayahs.length, 7);
      expect(f.ayahs.first.text.contains('﻿'), isFalse);
    });

    test('rejects data whose ayah count does not match', () {
      final eds = _fixture(112);
      for (final e in eds) {
        (e['ayahs'] as List).removeLast();
        e['numberOfAyahs'] = 3;
      }
      expect(() => parseSurah(112, eds, fatiha: _fixture(1)),
          throwsA(isA<QuranDataException>()));
    });

    test('rejects inconsistent metadata', () {
      final eds = _fixture(112);
      eds.first['numberOfAyahs'] = 5;
      expect(() => parseSurah(112, eds, fatiha: _fixture(1)),
          throwsA(isA<QuranDataException>()));
    });
  });

  test('AlQuranCloudSource fetches once and caches; Fatiha fetched for basmala',
      () async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add(req.url.path);
      final n = int.parse(req.url.pathSegments[2]);
      return http.Response.bytes(
          utf8.encode(jsonEncode({'code': 200, 'data': _fixture(n)})), 200);
    });
    final src = AlQuranCloudSource(client: client);
    final s = await src.surah(112);
    await src.surah(112);
    expect(s.ayahs.length, 4);
    expect(calls.length, 2); // 112 + الفاتحة للبسملة
  });

  Future<_FakePlayer> showLesson(WidgetTester t, String band,
      {int repeat = 1}) async {
    final player = _FakePlayer();
    final lesson = Lesson.fromJson({
      'id': 'q',
      'title': 'الإخلاص',
      'icon': '⭐',
      'band': band,
      'source_type': 'quran',
      'steps': [
        {'type': 'surah', 'surah': 112, 'repeat_each': repeat},
        {'type': 'reward', 'stars': 3},
      ],
    });
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const LessonScreen(lessonId: 'q')),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        lessonProvider('q').overrideWith((_) async => lesson),
        quranSourceProvider.overrideWithValue(_FakeSource()),
        quranPlayerProvider.overrideWithValue(player),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await t.pumpAndSettle();
    return player;
  }

  testWidgets(
      '5-7: shows basmala and ayahs, plays basmala then each ayah, then Next',
      (t) async {
    final player = await showLesson(t, 'atfal');
    expect(find.byKey(const Key('basmala')), findsOneWidget);
    expect(find.byKey(const Key('ayahs')), findsOneWidget);
    expect(find.byKey(const Key('next_button')), findsNothing);
    await t.tap(find.byKey(const Key('surah_play')));
    await t.pumpAndSettle();
    expect(player.played.length, 5); // البسملة + 4 آيات
    expect(find.byKey(const Key('next_button')), findsOneWidget);
  });

  testWidgets('the child is told how many times each ayah is repeated',
      (t) async {
    await showLesson(t, 'atfal', repeat: 2);
    expect(find.text('نردّد خلف الشيخ: كل آية مرتين'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await showLesson(t, 'atfal', repeat: 3);
    expect(find.text('نردّد خلف الشيخ: كل آية 3 مرات'), findsOneWidget);
  });

  testWidgets('toddlers: audio only, no Quran text on screen', (t) async {
    await showLesson(t, 'buraem');
    expect(find.byKey(const Key('basmala')), findsNothing);
    expect(find.byKey(const Key('ayahs')), findsNothing);
    expect(find.byWidgetPredicate((w) => w is EmojiOrText && w.text == '⭐'),
        findsOneWidget);
  });
}

class _MemCache implements QuranCacheStore {
  final data = <int, String>{};
  @override
  Future<String?> read(int surah) async => data[surah];
  @override
  Future<void> write(int surah, String payload) async => data[surah] = payload;
}

void cacheTests() {
  AlQuranCloudSource remoteCounting(List<String> calls, {bool fail = false}) =>
      AlQuranCloudSource(
        client: MockClient((req) async {
          if (fail) throw Exception('offline');
          calls.add(req.url.path);
          final n = int.parse(req.url.pathSegments[2]);
          return http.Response.bytes(
              utf8.encode(jsonEncode({'code': 200, 'data': _fixture(n)})), 200);
        }),
      );

  test('a surah loaded once opens later without internet', () async {
    final cache = _MemCache();
    final calls = <String>[];
    await CachingQuranSource(remote: remoteCounting(calls), cache: cache)
        .surah(112);
    expect(cache.data.keys.toSet(), {112, 1});

    // تشغيل جديد للتطبيق بلا إنترنت
    final offline = CachingQuranSource(
        remote: remoteCounting(<String>[], fail: true), cache: cache);
    final s = await offline.surah(112);
    expect(s.ayahs.length, 4);
    expect(s.basmala, isNotNull);
  });

  test('what is saved on the phone is known without asking the internet',
      () async {
    final cache = _MemCache();
    final calls = <String>[];
    CachingQuranSource source() =>
        CachingQuranSource(remote: remoteCounting(calls), cache: cache);
    expect(await source().saved(112), isNull);
    // نص السورة بلا الفاتحة لا يكفي: البسملة منها.
    cache.data[112] = jsonEncode(_fixture(112));
    expect(await source().saved(112), isNull);
    cache.data[1] = jsonEncode(_fixture(1));
    final s = (await source().saved(112))!;
    expect(s.ayahs, hasLength(4));
    // التلاوة كاملة: البسملة ثم الآيات بترتيبها.
    expect(s.recitation, [
      s.basmala!.audioUrl,
      for (final a in s.ayahs) a.audioUrl,
    ]);
    final fatiha = (await source().saved(1))!;
    expect(fatiha.recitation, hasLength(7));
    expect(s.recitation.first, fatiha.recitation.first);
    // نسخة ناقصة أو تالفة كأنها ليست محفوظة.
    final short = _fixture(112);
    (short.first['ayahs'] as List).removeLast();
    for (final bad in [jsonEncode(short), 'x', '[]']) {
      cache.data[112] = bad;
      expect(await source().saved(112), isNull, reason: bad.substring(0, 1));
    }
    expect(calls, isEmpty);
  });

  test('a copy cached with another reciter is refetched', () async {
    final cache = _MemCache();
    final old = _fixture(112);
    for (final e in old) {
      if ((e['edition'] as Map)['format'] == 'audio') {
        (e['edition'] as Map)['identifier'] = 'ar.minshawi';
      }
    }
    cache.data[112] = jsonEncode(old);
    final calls = <String>[];
    await CachingQuranSource(remote: remoteCounting(calls), cache: cache)
        .surah(112);
    expect(calls.any((c) => c.contains('/112/')), isTrue);
  });

  test('a corrupted cached copy is refetched and verified', () async {
    final cache = _MemCache();
    final bad = _fixture(112);
    (bad.first['ayahs'] as List).removeLast();
    cache.data[112] = jsonEncode(bad);
    final calls = <String>[];
    final s =
        await CachingQuranSource(remote: remoteCounting(calls), cache: cache)
            .surah(112);
    expect(s.ayahs.length, 4);
    expect(calls, isNotEmpty);
  });
}
