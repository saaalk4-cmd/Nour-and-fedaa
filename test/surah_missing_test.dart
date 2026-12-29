import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/widgets/surah_missing.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';

List<Map<String, dynamic>> _fixture(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map)['data'] as List)
        .cast<Map<String, dynamic>>();

/// مصدر السور على هاتف قد ينقطع عنه الإنترنت.
class _Source implements QuranSource {
  bool offline = true;

  /// كم مرة سُئل.
  int asked = 0;

  /// إنترنت بطيء: لا يصل الجواب إلا معه.
  Completer<void>? answer;

  @override
  Future<Surah> surah(int n) async {
    asked++;
    await answer?.future;
    if (offline) throw const SocketException('offline');
    return parseSurah(n, _fixture(n), fatiha: _fixture(1));
  }
}

/// نص السورة لم يصل بعد: يعرف الطفل السبب، وتصل وحدها حين يعود الإنترنت.
void main() {
  late _Source source;
  setUpAll(loadAppFont);
  setUp(() => source = _Source());

  Future<void> open(WidgetTester t, {bool textFree = false}) async {
    await t.pumpWidget(ProviderScope(
      overrides: [quranSourceProvider.overrideWithValue(source)],
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Consumer(
                builder: (_, ref, __) => ref.watch(surahProvider(112)).when(
                    loading: () => const Text('…'),
                    error: (_, __) => SurahMissing(112, textFree: textFree),
                    data: (s) => Text('وصلت ${s.ayahs.length}'))),
          ),
        ),
      ),
    ));
    await t.pump();
    expect(find.byType(SurahMissing), findsOneWidget);
  }

  final retry = find.byKey(const Key('surah_retry'));
  final trying = find.byType(CircularProgressIndicator);
  final come = find.text('وصلت 4');

  testWidgets('says what did not come, and that it needs the internet once',
      (t) async {
    await open(t);
    expect(find.text('لم تصل السورة بعد'), findsOneWidget);
    expect(find.text('تحتاج إلى الإنترنت أول مرة فقط.'), findsOneWidget);
    expect(find.text('حاول مرة أخرى'), findsOneWidget);
  });

  testWidgets('a touch is seen to try, even when it fails at once', (t) async {
    await open(t);
    expect(trying, findsNothing);
    await t.tap(retry);
    await t.pump();
    expect(source.asked, 2);
    await t.pump(const Duration(milliseconds: 300));
    expect(trying, findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(trying, findsNothing);

    source.offline = false;
    await t.tap(retry);
    await t.pump();
    await t.pump();
    expect(come, findsOneWidget);
  });

  testWidgets('tries by itself, less and less often', (t) async {
    await open(t);
    final at = <int>[];
    for (var second = 1; second <= 200; second++) {
      final before = source.asked;
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(trying, findsNothing);
      if (source.asked > before) at.add(second);
    }
    expect(at, [5, 15, 35, 75, 135, 195]);

    source.offline = false;
    await t.pump(const Duration(seconds: 60));
    await t.pump();
    expect(come, findsOneWidget);
  });

  testWidgets('waits for a slow answer, and does not ask twice', (t) async {
    await open(t);
    source.answer = Completer();
    await t.pump(const Duration(seconds: 5));
    expect(source.asked, 2);
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(source.asked, 2);
    // ومن لمس الزر عرف أنها في الطريق.
    await t.tap(retry);
    await t.pump(const Duration(seconds: 3));
    expect(source.asked, 2);
    expect(trying, findsOneWidget);
    source.offline = false;
    source.answer!.complete();
    await t.pump();
    await t.pump();
    expect(come, findsOneWidget);
  });

  testWidgets('comes with the family who went to turn the internet on',
      (t) async {
    await open(t);
    for (final s in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    source.offline = false;
    await t.pump(const Duration(minutes: 5));
    expect(source.asked, 1);
    for (final s in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    await t.pump();
    expect(source.asked, 2);
    expect(come, findsOneWidget);
  });

  testWidgets('a toddler gets a picture and a button, read out by the phone',
      (t) async {
    final semantics = t.ensureSemantics();
    await open(t, textFree: true);
    expect(find.textContaining(RegExp('[ء-ي]')), findsNothing);
    expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    expect(
        find.bySemanticsLabel(
            'لم تصل السورة بعد. تحتاج إلى الإنترنت أول مرة فقط.'),
        findsOneWidget);
    expect(find.bySemanticsLabel('حاول مرة أخرى'), findsOneWidget);
    source.offline = false;
    await t.tap(retry);
    await t.pump();
    await t.pump();
    expect(come, findsOneWidget);
    semantics.dispose();
  });
}
