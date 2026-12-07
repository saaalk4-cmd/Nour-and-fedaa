import 'package:buraq/data/repositories/hadith_repository.dart';
import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/data/repositories/session_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/domain/course_session.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buraem year: 70 sessions of two lessons over 7 units of 10', () async {
    final all = await SessionRepository().forBand(AgeBand.buraem);
    expect(all.length, 70);
    expect(all.every((s) => s.lessons.length == 2), isTrue);
    for (var u = 1; u <= 7; u++) {
      expect(all.where((s) => s.unit == u).length, 10, reason: 'unit $u');
    }
    // الدرس الأول قرآن دائمًا، والسور السبع كلها مغطاة.
    final repo = LessonRepository();
    final surahs = <int>{};
    for (final s in all) {
      final q = await repo.byId(s.lessons[0]);
      expect(q.sourceType, 'quran', reason: q.id);
      surahs.addAll(
          q.steps.where((x) => x.type == StepType.surah).map((x) => x.surah));
    }
    expect(surahs, {1, 112, 113, 114, 108, 103, 110});
  });

  test('buraem year lessons: text-free, valid, audio files exist when linked',
      () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    final all = await SessionRepository().forBand(AgeBand.buraem);
    final repo = LessonRepository();
    final letters = <String>{};
    for (final s in all) {
      for (final id in s.lessons) {
        final l = await repo.byId(id);
        expect(l.band, AgeBand.buraem);
        expect(l.textFreeForChild, isTrue);
        expect(l.steps.last.type, StepType.reward);
        for (final st in l.steps) {
          if (st.audio != null) {
            expect(assets.contains(st.audio), isTrue,
                reason: '$id ${st.audio}');
            expect(l.audioLicense, isNotNull, reason: id);
          }
          if (st.type == StepType.choose) {
            expect(st.options.toSet().length, st.options.length, reason: id);
          }
        }
        if (l.title.startsWith('صوت ')) letters.add(l.title.substring(4));
      }
    }
    // مستوى 3–4: عشرة حروف مركّزة بدل ثمانية وعشرين.
    expect(letters.length, 10);
  });

  test('buraem: surahs come shortest first, Fatiha last', () async {
    final all = await SessionRepository().forBand(AgeBand.buraem);
    final repo = LessonRepository();
    final order = <int>[];
    for (final s in all) {
      final q = await repo.byId(s.lessons[0]);
      for (final x in q.steps.where((x) => x.type == StepType.surah)) {
        if (!order.contains(x.surah)) order.add(x.surah);
      }
    }
    expect(order.first, 112);
    expect(order.last, 1);
  });

  test('buraem small (2–3): 70 sessions, sound play only, no letter lessons',
      () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    final c = Child(
        id: 1, nickname: 'a', avatar: 'a', birthYear: 2024, birthMonth: 6);
    final now = DateTime(2026, 12, 7);
    expect(
        courseKeyFor(c.band(now: now), c.ageYears(now: now)), 'buraem_small');
    final all = await SessionRepository().forChild(c, now: now);
    expect(all.length, 70);
    final repo = LessonRepository();
    for (final s in all) {
      for (final id in s.lessons) {
        expect(id.startsWith('bs_'), isTrue, reason: id);
        final l = await repo.byId(id);
        expect(l.textFreeForChild, isTrue);
        expect(l.title.startsWith('صوت '), isFalse, reason: id);
        for (final st in l.steps) {
          if (st.audio != null) {
            expect(assets.contains(st.audio), isTrue,
                reason: '$id ${st.audio}');
          }
        }
      }
    }
  });

  test('course key and level label by age', () {
    expect(courseKeyFor(AgeBand.buraem, 2), 'buraem_small');
    expect(courseKeyFor(AgeBand.buraem, 3), 'buraem');
    expect(courseKeyFor(AgeBand.atfal, 6), 'atfal');
    expect(courseLevelLabel(AgeBand.buraem, 2), isNotNull);
    expect(courseLevelLabel(AgeBand.buraem, 4), isNotNull);
    expect(courseLevelLabel(AgeBand.nashia, 9), isNull);
  });

  test('today session: first unfinished, then the last when all done', () {
    const a = CourseSession(n: 1, unit: 1, unitTitle: 'u', lessons: ['x', 'y']);
    const b = CourseSession(n: 2, unit: 1, unitTitle: 'u', lessons: ['z', 'w']);
    expect(pickTodaySession([a, b], {})!.n, 1);
    expect(pickTodaySession([a, b], {'x'})!.n, 1);
    expect(pickTodaySession([a, b], {'x', 'y'})!.n, 2);
    expect(pickTodaySession([a, b], {'x', 'y', 'z', 'w'})!.n, 2);
    expect(pickTodaySession([], {}), isNull);
  });

  test('session numbering must be continuous', () {
    expect(
        () => CourseSession.listFromJsonString(
            '{"sessions":[{"n":2,"unit":1,"unit_title":"u","lessons":["a"]}]}'),
        throwsFormatException);
  });

  test('atfal year: 70 sessions, Quran first, all lessons valid and reachable',
      () async {
    final all = await SessionRepository().forBand(AgeBand.atfal);
    expect(all.length, 70);
    final repo = LessonRepository();
    final surahs = <int>{};
    for (final s in all) {
      expect(s.lessons.length, 2);
      final q = await repo.byId(s.lessons[0]);
      expect(q.sourceType, 'quran', reason: q.id);
      surahs.addAll(
          q.steps.where((x) => x.type == StepType.surah).map((x) => x.surah));
      final b = await repo.byId(s.lessons[1]);
      expect(b.band, AgeBand.atfal, reason: b.id);
      for (final st in [...q.steps, ...b.steps]) {
        if (st.type == StepType.choose) {
          expect(st.options.toSet().length, st.options.length, reason: b.id);
        }
      }
    }
    expect(surahs.containsAll({109, 111, 106, 107, 105, 104, 102}), isTrue);
    // العربية: 28 درسًا في الحصص 1، 3، 5، 7 من كل وحدة؛ تبدأ بالحروف الـ18
    // التي لم تُدرَّس في البراعم، ثم أشكال الحرف، ثم الحركات.
    final arabic = [
      for (final s in all)
        if (s.lessons[1].startsWith('ay_ar_')) s.lessons[1]
    ];
    expect(arabic.length, 28);
    expect(arabic.take(8), [
      'ay_ar_l1',
      'ay_ar_l2',
      'ay_ar_l3',
      'ay_ar_l4',
      'ay_ar_l5',
      'ay_ar_l6',
      'ay_ar_f1',
      'ay_ar_f2'
    ]);
    expect(arabic.skip(8), [...arabic.skip(8)]..sort());
    final taught = <String>{};
    for (final id in arabic.take(6)) {
      final l = await repo.byId(id);
      for (final st in l.steps.where((x) => x.type == StepType.choose)) {
        taught.add(st.options[st.answer]);
        expect(st.audio, isNotNull, reason: id);
      }
    }
    expect(taught.length, 18);
    // السور: الأقصر أولًا.
    final order = <int>[];
    for (final s in all) {
      final q = await repo.byId(s.lessons[0]);
      for (final x in q.steps.where((x) => x.type == StepType.surah)) {
        if (!order.contains(x.surah)) order.add(x.surah);
      }
    }
    expect(order.first, 106);
    expect(
        order.contains(104) && order.indexOf(104) > order.indexOf(102), isTrue);
  });

  test('atfal units: no topic lesson repeats before the review unit', () async {
    final all = await SessionRepository().forBand(AgeBand.atfal);
    final seen = <String>{};
    for (final s in all.where((s) => s.unit < 7)) {
      final id = s.lessons[1];
      if (id.startsWith('ay_ar_') || RegExp(r'^ay_s\d+_t$').hasMatch(id))
        continue;
      expect(seen.add(id), isTrue, reason: id);
    }
    expect(seen.length, 24);
  });

  test('nashia year: 70 sessions, Quran first, all lessons valid and reachable',
      () async {
    final all = await SessionRepository().forBand(AgeBand.nashia);
    expect(all.length, 70);
    final repo = LessonRepository();
    final surahs = <int>{};
    for (final s in all) {
      expect(s.lessons.length, 2);
      final q = await repo.byId(s.lessons[0]);
      expect(q.sourceType, 'quran', reason: q.id);
      surahs.addAll(
          q.steps.where((x) => x.type == StepType.surah).map((x) => x.surah));
      final b = await repo.byId(s.lessons[1]);
      expect(b.band, AgeBand.nashia, reason: b.id);
      for (final st in [...q.steps, ...b.steps]) {
        if (st.type == StepType.choose) {
          expect(st.options.toSet().length, st.options.length, reason: b.id);
          expect(st.answer, inInclusiveRange(0, st.options.length - 1),
              reason: b.id);
        }
      }
    }
    expect(surahs.containsAll({93, 94, 95, 97, 99, 100, 101}), isTrue);
    final arabic = [
      for (final s in all)
        if (s.lessons[1].startsWith('ny_ar_')) s.lessons[1]
    ];
    expect(arabic.length, 28);
    expect(arabic, [...arabic]..sort());
  });

  test('nashia: shortest surahs first, themed units without repeats, a reading per unit',
      () async {
    final all = await SessionRepository().forBand(AgeBand.nashia);
    final repo = LessonRepository();
    final first = await repo.byId(all.first.lessons[0]);
    expect(first.steps.first.surah, 97); // القدر أقصر سورة
    final topics = <String>[];
    for (final s in all.take(60)) {
      final id = s.lessons[1];
      if (!id.startsWith('ny_ar_') &&
          !id.startsWith('ny_read_') &&
          !id.endsWith('_t')) {
        topics.add(id);
      }
    }
    expect(topics.length, 24);
    expect(topics.toSet().length, 24, reason: 'no topic repeats before review');
    for (var u = 0; u < 7; u++) {
      final read = await repo.byId(all[u * 10 + 9].lessons[1]);
      expect(read.id, 'ny_read_0${u + 1}');
      expect(read.steps.first.type, StepType.read);
      expect(read.steps.first.audio, isNotNull, reason: read.id);
      expect(read.steps.where((x) => x.type == StepType.choose).length, 4);
    }
  });

  test('murahiqun: shortest surahs first, themed units without repeats, a reading per unit',
      () async {
    final all = await SessionRepository().forBand(AgeBand.murahiqun);
    final repo = LessonRepository();
    final first = await repo.byId(all.first.lessons[0]);
    expect(first.steps.first.surah, 86); // الطارق أقصر سورة في السنة
    final topics = <String>[];
    for (final s in all.take(60)) {
      final id = s.lessons[1];
      if (!id.startsWith('mr_ar_') &&
          !id.startsWith('m_arabic_') &&
          !id.startsWith('mr_read_') &&
          !id.endsWith('_t')) {
        topics.add(id);
      }
    }
    expect(topics.length, 24);
    expect(topics.toSet().length, 24, reason: 'no topic repeats before review');
    for (var u = 0; u < 7; u++) {
      final read = await repo.byId(all[u * 10 + 9].lessons[1]);
      expect(read.id, 'mr_read_0${u + 1}');
      expect(read.steps.first.type, StepType.read);
      expect(read.steps.first.audio, isNotNull, reason: read.id);
      expect(read.steps.where((x) => x.type == StepType.choose).length, 4);
    }
  });

  test(
      'murahiqun year: 70 sessions, Quran first, all lessons valid and reachable',
      () async {
    final all = await SessionRepository().forBand(AgeBand.murahiqun);
    expect(all.length, 70);
    final repo = LessonRepository();
    final surahs = <int>{};
    final hadith = HadithRepository();
    for (final s in all) {
      expect(s.lessons.length, 2);
      final q = await repo.byId(s.lessons[0]);
      expect(q.sourceType, 'quran', reason: q.id);
      surahs.addAll(
          q.steps.where((x) => x.type == StepType.surah).map((x) => x.surah));
      final b = await repo.byId(s.lessons[1]);
      expect(b.band, AgeBand.murahiqun, reason: b.id);
      for (final st in [...q.steps, ...b.steps]) {
        if (st.type == StepType.choose) {
          expect(st.options.toSet().length, st.options.length, reason: b.id);
          expect(st.answer, inInclusiveRange(0, st.options.length - 1),
              reason: b.id);
        }
        if (st.type == StepType.hadith) await hadith.byId(st.hadith!);
      }
    }
    expect(surahs.containsAll({83, 84, 86, 88, 92, 96, 98}), isTrue);
    final arabic = [
      for (final s in all)
        if (s.lessons[1].startsWith('mr_ar_')) s.lessons[1]
    ];
    expect(arabic.length, 20);
    expect(arabic, [...arabic]..sort());
  });

  test('atfal Arabic marks: the right option really carries the asked mark',
      () async {
    final repo = LessonRepository();
    const names = {
      'فتحة': '\u064e',
      'ضمة': '\u064f',
      'كسرة': '\u0650',
      'سكون': '\u0652',
      'شدّة': '\u0651',
      'تنوين فتح': '\u064b',
      'تنوين ضم': '\u064c',
      'تنوين كسر': '\u064d',
    };
    for (var i = 1; i <= 28; i++) {
      final l = await repo.byId('ay_ar_${i.toString().padLeft(2, '0')}');
      for (final s in l.steps.where((s) => s.type == StepType.choose)) {
        final q = s.question!;
        if (q.startsWith('أيّ حرف عليه ')) {
          final mark = names[q.substring(13, q.length - 1)]!;
          expect(s.options[s.answer].endsWith(mark), isTrue,
              reason: '${l.id} $q');
          for (var j = 0; j < s.options.length; j++) {
            if (j != s.answer) expect(s.options[j].endsWith(mark), isFalse);
          }
        }
        if (q.startsWith('ما العلامة على الحرف')) {
          final mark = names[s.options[s.answer]]!;
          expect(s.prompt!.endsWith(mark), isTrue, reason: '${l.id} $q');
        }
      }
    }
  });
}
