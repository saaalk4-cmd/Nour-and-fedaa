import 'dart:convert';
import 'dart:io';

import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('kids 2: 70 sessions of two lessons over 7 units of 10', () async {
    final all = await SessionRepository().forLevel(CourseLevel.atfal2);
    expect(all.length, 70);
    expect(all.every((s) => s.lessons.length == 2), isTrue);
    for (var u = 1; u <= 7; u++) {
      expect(all.where((s) => s.unit == u).length, 10, reason: 'unit $u');
    }
  });

  test('kids 2: new surahs shortest first, each with an older one reviewed',
      () async {
    final all = await SessionRepository().forLevel(CourseLevel.atfal2);
    final repo = LessonRepository();
    final order = <int>[];
    final reviewed = <int>{};
    for (final s in all) {
      final q = await repo.byId(s.lessons[0]);
      expect(q.sourceType, 'quran', reason: q.id);
      final surahs = q.steps
          .where((x) => x.type == StepType.surah)
          .map((x) => x.surah)
          .toList();
      if (s.unit < 7 && !order.contains(surahs.first)) order.add(surahs.first);
      reviewed.addAll(surahs.skip(1));
    }
    expect(order, [91, 87, 82]);
    // كل السور اللي اتحفظت في البراعم وأطفال 1 بتتراجع.
    expect(
        reviewed.containsAll({
          112,
          113,
          114,
          108,
          103,
          110,
          1,
          106,
          105,
          111,
          109,
          107,
          102,
          104
        }),
        isTrue);
  });

  test('kids 2: every lesson a child sees is approved and well formed',
      () async {
    final all = await SessionRepository().forLevel(CourseLevel.atfal2);
    final repo = LessonRepository();
    for (final s in all) {
      for (final id in s.lessons) {
        final l = await repo.byId(id);
        expect(l.contentVerified, isTrue, reason: id);
        expect(l.band, AgeBand.atfal, reason: id);
        expect(l.steps.last.type, StepType.reward, reason: id);
        for (final st in l.steps) {
          if (st.type == StepType.choose) {
            expect(st.options.toSet().length, st.options.length, reason: id);
          }
          if (st.type == StepType.hadith) {
            expect(File('assets/content/hadith/${st.hadith}.json').existsSync(),
                isTrue,
                reason: '$id ${st.hadith}');
          }
        }
      }
    }
  });

  test('kids 2: new religious lessons wait outside the app as drafts',
      () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();
    expect(assets.any((a) => a.contains('/drafts/')), isFalse);
    expect(assets.any((a) => a.contains('lessons/d_a2_')), isFalse);
    final drafts = Directory('content/drafts/atfal2')
        .listSync()
        .whereType<File>()
        .toList();
    expect(drafts.length, 24);
    for (final f in drafts) {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      expect(j['content_verified'], isFalse, reason: f.path);
      final l = Lesson.fromJsonString(f.readAsStringSync());
      for (final st in l.steps.where((x) => x.type == StepType.hadith)) {
        expect(File('assets/content/hadith/${st.hadith}.json').existsSync(),
            isTrue,
            reason: '${l.id} ${st.hadith}');
      }
    }
  });

  test('kids 2: reading and tracing words, not just letters', () async {
    final repo = LessonRepository();
    final traces = <String>[];
    var orders = 0, reads = 0;
    for (var i = 1; i <= 28; i++) {
      final l = await repo.byId('a2_ar_${i.toString().padLeft(2, '0')}');
      for (final st in l.steps) {
        if (st.type == StepType.trace) traces.add(st.prompt!);
        if (st.type == StepType.order) orders++;
        if (st.type == StepType.read) reads++;
      }
    }
    expect(traces.every((w) => w.length >= 3), isTrue);
    expect(orders, greaterThanOrEqualTo(12));
    expect(reads, 8);
  });
}
