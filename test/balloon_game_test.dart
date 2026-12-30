import 'dart:math';

import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/balloon_game.dart';
import 'package:buraq/domain/letter_sounds.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/features/home/play_corner.dart';
import 'package:buraq/features/play/balloon_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/contrast.dart';
import 'helpers/narrow_phone.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// يسجّل ما شُغّل من أصوات بدل تشغيلها.
class _Audio implements LessonAudio {
  final played = <String>[];
  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}

Child _kid({int birthYear = 2020}) => Child(
    id: 8,
    nickname: 'مريم',
    avatar: 'star',
    birthYear: birthYear,
    birthMonth: 1);

/// يُجري الدور [seconds] ثانية ويجمع كل بالون ظهر فيه.
/// [longestWait]: أطول مدة مرّت بلا بالون مطلوب ظاهر.
({List<Balloon> all, double longestWait}) fly(BalloonRound r, double seconds,
    {double dt = 0.05}) {
  final seen = <int, Balloon>{for (final b in r.balloons) b.id: b};
  var wait = 0.0;
  var longest = 0.0;
  for (var t = 0.0; t < seconds; t += dt) {
    r.tick(dt);
    for (final b in r.balloons) {
      seen[b.id] = b;
    }
    final inSight = r.balloons.any((b) => b.target && !b.popped && b.y < 1.0);
    wait = inSight ? 0 : wait + dt;
    longest = max(longest, wait);
  }
  return (all: seen.values.toList(), longestWait: longest);
}

void main() {
  group('balloon round', () {
    test('the wanted letter is in sight from the start and keeps coming', () {
      for (final l in BalloonLevel.values) {
        for (var seed = 0; seed < 20; seed++) {
          final r = BalloonRound.start(l, random: Random(seed));
          expect(r.balloons.where((b) => b.target && b.y < 1.0), isNotEmpty);
          final run = fly(r, 60);
          final targets = run.all.where((b) => b.target).length;
          expect(targets / run.all.length, greaterThan(0.3),
              reason: '$l seed $seed');
          expect(run.longestWait, lessThan(6), reason: '$l seed $seed');
          // ما طار بلا فرقعة لا يُحسب خطأ.
          expect(r.misses, 0);
          expect(r.balloons.where((b) => !b.popped).length,
              lessThanOrEqualTo(l.maxUp));
        }
      }
    });

    test('a new balloon never comes up over the one nearest to it', () {
      for (final l in BalloonLevel.values) {
        final gap = l.size + BalloonRound.swayGap;
        for (var seed = 0; seed < 30; seed++) {
          final r = BalloonRound.start(l, random: Random(seed));
          final rnd = Random(seed + 100);
          final seen = <int>{};
          var checked = 0;
          for (var t = 0.0; t < 90; t += 0.05) {
            for (final b in r.balloons) {
              if (!seen.add(b.id)) continue;
              // أقرب بالون طائر إليه رأسيًا لا يتلاقى معه أفقيًا.
              final others = [
                for (final o in r.balloons)
                  if (o.id != b.id &&
                      !o.popped &&
                      (o.y - b.y).abs() < BalloonRound.overlapY)
                    o,
              ]..sort((p, q) => (p.y - b.y).abs().compareTo((q.y - b.y).abs()));
              if (others.isNotEmpty) {
                checked++;
                expect((others.first.x - b.x).abs(),
                    greaterThanOrEqualTo(gap - 1e-9),
                    reason: '$l seed $seed balloon ${b.id}');
              }
              expect(
                  b.x, inInclusiveRange(BalloonRound.minX, BalloonRound.maxX));
            }
            r.tick(0.05);
            // الطفل يفرقع أحيانًا ما يراه، فتفرغ أماكن وتمتلئ.
            for (final b in [...r.balloons]) {
              if (b.target &&
                  !b.popped &&
                  b.y < 0.8 &&
                  rnd.nextDouble() < 0.05) {
                r.pop(b.id);
              }
            }
            if (r.done) break;
          }
          expect(checked, greaterThan(3), reason: '$l seed $seed');
        }
      }
    });

    test('free spans leave room around every balloon', () {
      expect(BalloonRound.freeSpans([], 0.3), [(0.14, 0.86)]);
      final one = BalloonRound.freeSpans([0.5], 0.3);
      expect(one.length, 2);
      expect(one[0].$1, 0.14);
      expect(one[0].$2, closeTo(0.2, 1e-9));
      expect(one[1].$1, closeTo(0.8, 1e-9));
      expect(one[1].$2, 0.86);
      // بالون على الحافة يترك الباقي كله.
      final edge = BalloonRound.freeSpans([0.14], 0.3);
      expect(edge.single.$1, closeTo(0.44, 1e-9));
      expect(edge.single.$2, 0.86);
      // بالونان في المنتصف تقريبًا لا يتركان مكانًا.
      expect(BalloonRound.freeSpans([0.4, 0.6], 0.31), isEmpty);
    });

    test('the letter pops; another balloon only shakes, counted once', () {
      final r = BalloonRound(
          level: BalloonLevel.medium, letter: 'ب', random: Random(1));
      final t = r.balloons.firstWhere((b) => b.target);
      final x = r.balloons.firstWhere((b) => !b.target);
      expect(r.pop(x.id), PopResult.miss);
      expect(r.pop(x.id), PopResult.miss);
      expect(r.misses, 1);
      expect(x.popped, isFalse);
      expect(r.pop(t.id), PopResult.hit);
      expect(r.pop(t.id), PopResult.ignored);
      expect(r.hits, 1);
      expect(r.pop(999), PopResult.ignored);
    });

    test('the round ends at its goal, and stars follow the mistakes', () {
      final r = BalloonRound(
          level: BalloonLevel.easy, letter: 'م', random: Random(2));
      var guard = 0;
      while (!r.done && guard++ < 20000) {
        r.tick(0.05);
        for (final b in [...r.balloons]) {
          if (b.target && !b.popped && b.y < 1.0) r.pop(b.id);
        }
      }
      expect(r.done, isTrue);
      expect(r.hits, BalloonLevel.easy.goal);
      expect(r.stars, 3);
      for (final b in [...r.balloons]) {
        expect(r.pop(b.id), PopResult.ignored);
      }
      // بعد النهاية لا بالونات جديدة، والباقي يطير.
      fly(r, 30);
      expect(r.balloons, isEmpty);
      expect([
        for (final m in [0, 1, 2, 3, 4, 9]) BalloonRound.starsFor(m)
      ], [
        3,
        3,
        2,
        2,
        1,
        1
      ]);
    });

    test('easy keeps look-alikes away; medium mixes them in', () {
      const alike = {'ت', 'ث', 'ن', 'ي'};
      final easy = fly(
              BalloonRound(
                  level: BalloonLevel.easy, letter: 'ب', random: Random(3)),
              120)
          .all;
      expect(easy.where((b) => !b.target).map((b) => b.glyph).toSet(),
          isNot(anyElement(isIn(alike))));
      expect(easy.where((b) => b.target).map((b) => b.glyph).toSet(), {'ب'});

      final medium = fly(
              BalloonRound(
                  level: BalloonLevel.medium, letter: 'ب', random: Random(3)),
              120)
          .all;
      expect(medium.where((b) => !b.target).map((b) => b.glyph).toSet(),
          anyElement(isIn(alike)));
      expect(medium.every((b) => b.target == (b.glyph == 'ب')), isTrue);
    });

    test('hard shows the letter at the start, middle and end of a word', () {
      final all = fly(
              BalloonRound(
                  level: BalloonLevel.hard, letter: 'ع', random: Random(4)),
              120)
          .all;
      final targets = all.where((b) => b.target).map((b) => b.glyph).toSet();
      expect(targets, containsAll(['عـ', 'ـعـ', 'ـع']));
      expect(formsOf('ع'), containsAll(targets));
      for (final b in all.where((b) => !b.target)) {
        expect(b.glyph.replaceAll('ـ', ''), isNot('ع'));
      }
      expect(formsOf('د'), ['د', 'ـد']);
      expect(formsOf('ب'), ['ب', 'بـ', 'ـبـ', 'ـب']);
      expect(lookAlikesOf('ج'), ['ح', 'خ']);
      expect(lookAlikesOf('م'), isEmpty);
      expect(arabicLetters.toSet(), hasLength(28));
    });

    test('a long pause does not make the balloons jump', () {
      final r = BalloonRound(
          level: BalloonLevel.hard, letter: 'س', random: Random(5));
      final before = {for (final b in r.balloons) b.id: b.y};
      r.tick(30);
      for (final b in r.balloons.where((b) => before.containsKey(b.id))) {
        expect(
            before[b.id]! - b.y, closeTo(BalloonLevel.hard.speed * 0.1, 1e-9));
      }
    });

    test('a new round brings another letter', () {
      for (var s = 0; s < 40; s++) {
        expect(
            BalloonRound.start(BalloonLevel.easy, avoid: 'ب', random: Random(s))
                .letter,
            isNot('ب'));
      }
      final letters = {
        for (var s = 0; s < 200; s++)
          BalloonRound.start(BalloonLevel.hard, random: Random(s)).letter
      };
      expect(letters.length, greaterThan(20));
    });

    test('the book keeps the best stars per level and ignores bad data', () {
      final b = const BalloonBook()
          .record(BalloonLevel.easy, 2)
          .record(BalloonLevel.easy, 1)
          .record(BalloonLevel.hard, 3);
      final back = BalloonBook.decode(b.encode());
      expect(back.starsOf(BalloonLevel.easy), 2);
      expect(back.starsOf(BalloonLevel.medium), 0);
      expect(back.starsOf(BalloonLevel.hard), 3);
      for (final bad in [null, '', '{', '[]', '{"s":{"easy":9,"hard":"3"}}']) {
        expect(BalloonBook.decode(bad).best, isEmpty, reason: '$bad');
      }
      expect(BalloonBook.key(7), 'balloons_7');
    });
  });

  group('balloon screen', () {
    late _Audio audio;

    Future<_MemSettings> open(WidgetTester t, {Child? kid}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final k = kid ?? _kid();
      final s = _MemSettings();
      audio = _Audio();
      await t.pumpWidget(ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => k),
          selectedChildIdProvider.overrideWith((_) => k.id),
          settingsRepositoryProvider.overrideWithValue(s),
          lessonAudioProvider.overrideWithValue(audio),
        ],
        child: const MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: BalloonGameScreen(seed: 1)),
        ),
      ));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      return s;
    }

    /// مراكز بالونات [kind] (t مطلوب، x غيره) الظاهرة كلها داخل السماء.
    Map<String, Offset> inSight(WidgetTester t, String kind) {
      final field = t.getRect(find.byKey(const Key('balloon_field')));
      final out = <String, Offset>{};
      for (final e in find
          .byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('balloon_${kind}_'))
          .evaluate()) {
        final box = e.renderObject! as RenderBox;
        final c = box.localToGlobal(box.size.center(Offset.zero));
        if (field.deflate(12).contains(c)) {
          out[(e.widget.key! as ValueKey<String>).value] = c;
        }
      }
      return out;
    }

    testWidgets('a balloon that leaves fades into the sky, it is not cut flat',
        (t) async {
      await open(t);
      final sky = find.byKey(const Key('balloon_field'));
      Iterable<Rect> balloons() => find
          .byWidgetPredicate((w) => switch (w.key) {
                ValueKey(:final String value) =>
                  RegExp(r'^balloon_[tx]_').hasMatch(value),
                _ => false,
              })
          .evaluate()
          .map((e) => t.getRect(find.byWidget(e.widget)));
      // حتى يكون وسط بالون عند سقف السماء، وهو أعرض ما فيه.
      final top = t.getRect(sky).top;
      Rect? leaving;
      for (var i = 0; leaving == null && i < 900; i++) {
        await t.pump(const Duration(milliseconds: 50));
        leaving = balloons()
            .where((b) => b.top < top - 30 && b.top > top - 40)
            .firstOrNull;
      }
      final picture = await photo(t);
      final dots = picture.width / t.getSize(find.byType(MaterialApp)).width;
      Color at(double x, double y) =>
          picture[(y * dots).round() * picture.width + (x * dots).round()];
      double far(double y) =>
          contrast(at(leaving!.center.dx, y), at(t.getRect(sky).left + 4, y));
      expect(far(top + 1), lessThan(1.1));
      expect(far(top + 34), greaterThan(1.4));
    });

    testWidgets('a 6-year-old pops the letter six times and wins the stars',
        (t) async {
      final s = await open(t);
      expect(find.text('بالونات الحروف'), findsOneWidget);
      expect(find.text('فرقع البالونات التي عليها هذا الحرف'), findsOneWidget);
      expect(find.byKey(const Key('balloon_forms')), findsNothing);
      // يُسمع صوت الحرف أول الدور مرة واحدة.
      String letter() =>
          t.widget<Text>(find.byKey(const Key('balloon_letter'))).data!;
      final first = letter();
      expect(audio.played, [letterSoundClip(first)]);

      var guard = 0;
      while (find.byKey(const Key('balloon_done')).evaluate().isEmpty &&
          guard++ < 600) {
        // بالون مطلوب لا يغطيه بالون آخر، كما يختار الطفل.
        final others = inSight(t, 'x').values;
        final clear = inSight(t, 't')
            .values
            .where((c) => others.every((o) => (o - c).distance > 100));
        if (clear.isNotEmpty) await t.tapAt(clear.first);
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('balloon_done')), findsOneWidget);
      // الاحتفال يبدأ مع الإطار التالي لآخر فرقعة.
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('confetti')), findsOneWidget);
      expect(find.text('أحسنت! فرقعت كل بالونات الحرف'), findsOneWidget);
      await fitsNarrowPhone(t, 'balloon_done');
      expect(
          BalloonBook.decode(s.data[BalloonBook.key(8)])
              .starsOf(BalloonLevel.medium),
          3);

      // مستوى أصعب: الحرف بأشكاله في الكلمة.
      await t.tap(find.byKey(const Key('balloon_harder')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('balloon_done')), findsNothing);
      expect(find.byKey(const Key('balloon_forms')), findsOneWidget);
      // حرف الدور الجديد يُسمع كذلك.
      expect(letter(), isNot(first));
      expect(audio.played, [letterSoundClip(first), letterSoundClip(letter())]);
    });

    testWidgets('little ones see no words, and a wrong balloon only shakes',
        (t) async {
      final semantics = t.ensureSemantics();
      await open(t, kid: _kid(birthYear: 2023));
      expect(find.text('بالونات الحروف'), findsNothing);
      expect(find.byKey(const Key('balloon_hint')), findsNothing);
      expect(find.byKey(const Key('balloon_letter')), findsOneWidget);

      MapEntry<String, Offset>? wrong;
      for (var i = 0; i < 150 && wrong == null; i++) {
        final xs = inSight(t, 'x');
        if (xs.isNotEmpty) {
          wrong = xs.entries.first;
        } else {
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      expect(wrong, isNotNull);
      await t.tapAt(wrong!.value);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(Key(wrong.key)), findsOneWidget);
      expect(find.bySemanticsLabel('فرقعت 0 من 5'), findsOneWidget);

      // من لا يقرأ يسمع الحرف من جديد بزر السماعة.
      expect(audio.played, hasLength(1));
      await t.tap(find.byKey(const Key('balloon_speak')));
      await t.pump(const Duration(milliseconds: 100));
      expect(audio.played, hasLength(2));
      expect(audio.played.toSet(), hasLength(1));
      expect(find.bySemanticsLabel('اسمع الحرف'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the play corner opens the balloons', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(
                body: SingleChildScrollView(child: PlayCorner()))),
        GoRoute(
            path: '/balloons',
            builder: (_, __) => const Scaffold(body: Text('balloons page'))),
      ]);
      await t.pumpWidget(MaterialApp.router(routerConfig: router));
      await t.pump();
      await t.tap(find.byKey(const Key('open_balloons')));
      await t.pumpAndSettle();
      expect(find.text('balloons page'), findsOneWidget);
    });

    testWidgets('the arabic section opens the balloons too', (t) async {
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) =>
                const Scaffold(body: Center(child: BalloonEntryTile()))),
        GoRoute(
            path: '/balloons',
            builder: (_, __) => const Scaffold(body: Text('balloons page'))),
      ]);
      await t.pumpWidget(MaterialApp.router(routerConfig: router));
      await t.pump();
      expect(find.text('أفرقع بالونات الحروف'), findsOneWidget);
      await t.tap(find.byKey(const Key('open_balloons_arabic')));
      await t.pumpAndSettle();
      expect(find.text('balloons page'), findsOneWidget);
    });
  });
}
