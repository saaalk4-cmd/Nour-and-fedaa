/// ما لا يراه الطفل إلا نادرًا، ولا يراه من يجرّب التطبيق: الهاتف بلا إنترنت، وآخر
/// كل لعبة، والميكروفون المشغول. لكل منها طريق إليه، يمشيه اختبار الخط الكبير
/// واختبار الوضوح.
library;

import 'dart:io';

import 'package:buraq/core/widgets/paused_content.dart';
import 'package:buraq/core/widgets/surah_missing.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:buraq/data/repositories/content_pause_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'asked.dart';
import 'played.dart';
import 'reached.dart';
import 'whole_app.dart';

/// [name] كما يراه طفل عمره [age] في الساعة [hour] من [day]، بعد أن يُحفظ [first]،
/// و[also] بدل ما في التطبيق (يُصنع من جديد كل مرة).
class Seldom {
  const Seldom(this.name, this.age, this.walk,
      {this.hour = 10, this.day, this.first, this.also});

  final String name;
  final int age, hour;
  final DateTime? day;
  final Future<void> Function()? first;
  final List<Override> Function()? also;
  final Future<void> Function(WidgetTester t, Look look) walk;
}

final seldomSeen = [
  for (final age in [3, 6, 9])
    Seldom('a surah without internet at age $age', age, _noSurah(age)),
  Seldom('a paused lesson at age 3', 3, _paused(['/lesson/bs_s010_t']),
      first: _pause),
  Seldom('a paused lesson and story at age 6', 6,
      _paused(['/lesson/a2_ar_05', '/story/s_nuh']),
      first: _pause),
  for (final (age, paths) in const [
    (3, ['/coloring/mosque', '/listen']),
    (6, ['/garden', '/hifz', '/ramadan']),
    (13, ['/parent/dashboard', '/tadabbur', '/who']),
  ])
    Seldom('a page that cannot be read at age $age', age, _notRead(paths)),
  Seldom('a phone that keeps nothing', 9, _fullPhone),
  const Seldom('the notice that nothing is kept', 6, _notice),
  Seldom('a microphone without permission', 6, _said('recite_denied')),
  Seldom('a busy microphone', 6, _said('recite_busy'),
      also: () => _mic(_Mic(busy: true))),
  Seldom('a try that brought no voice', 6, _said('recite_silent', stop: true),
      also: () => _mic(_Mic(heard: false))),
  Seldom('a try that found no room', 6, _said('recite_full', stop: true),
      also: () => _mic(_Mic(heard: false), room: false)),
  Seldom('a surah in the voice of the child', 9, _ownVoice,
      also: () => _mic(_Mic())),
  for (final (age, games) in [
    (3, [memoryPlayed, balloonsPlayed]),
    (6, [wordsPlayed, memoryPlayed, balloonsPlayed]),
    (9, [sentencesPlayed, sentenceOtherwise, hiddenWordsPlayed]),
  ])
    Seldom('the end of each game at age $age', age, (t, look) async {
      for (final game in games) {
        await game(t, look);
      }
    }),
  const Seldom('a stage of reading mastered or not', 6, qaidaPlayed),
  const Seldom('the next ayah known or not', 9, nextAyahPlayed),
  for (final age in [3, 6, 9])
    Seldom('what was left halfway at age $age', age, goesOn(age),
        first: leftHalfway(age)),
  Seldom('a full day', 9, dayWon,
      day: fridayBeforeArafah, first: aFullDay, also: itsWins),
  const Seldom('an occasion with all its deeds', 9, occasionsKept),
  const Seldom('a garden that is played with', 6, gardenPlayed,
      first: aFewStars),
  const Seldom('a goal of each kind', 13, goalsReached),
  for (final age in [3, 6]) ...[
    Seldom('a letter written at age $age', age, letterWritten),
    Seldom('a picture finished at age $age', age, pictureFinished),
  ],
  const Seldom('a surah in every state', 9, surahsInEveryState,
      first: itsSurahs),
  const Seldom('a phone that is with the child', 6, handedOver),
  for (final age in [3, 9])
    Seldom('the end of the day at age $age', age, timeUp),
  const Seldom('the end of a unit', 6, unitDone),
  const Seldom('the end of the course', 13, endOfTheCourse, also: courseDone),
  for (final age in [3, 9])
    Seldom('listening at night at age $age', age, heardAtNight,
        hour: 22, also: quietNight),
  const Seldom('an account being made', 9, signedUp, also: hisAccount),
  const Seldom('a PIN chosen and changed', 9, pinChosen),
  const Seldom('a forgotten PIN', 9, pinForgotten, also: hisAccount),
  Seldom('a parent who came with Google', 9, withGoogle,
      also: () => hisAccount(SignInMethod.google)),
  const Seldom('a family that is not on the phone', 9, familyNotHere,
      also: farFromTheFamily),
  const Seldom('an age that is not for the app', 9, wrongAge),
  for (final age in [3, 6, 9])
    Seldom('the level asked at age $age', age, levelAsked),
  const Seldom('what is seldom said in the dashboard', 8, seldomInTheDashboard,
      first: outgrewIt, also: noReminders),
  const Seldom('recitations being saved', 9, recitationsSaved,
      also: itsDownload),
  const Seldom('a report that was sent', 6, reported, first: aLesson),
  const Seldom('the days around Ramadan', 9, aroundRamadan),
  const Seldom('what only some lessons have', 6, inSomeLessons),
  for (final age in [3, 9])
    Seldom('what is said to anyone at age $age', age, saidToAnyone),
];

/// أوقف فريق براق درسًا وقصة ليراجعهما.
Future<void> _pause() => SettingsRepository().write(ContentPauseRepository.key,
    '{"lessons_off":["bs_s010_t","a2_ar_05"],"stories_off":["s_nuh"]}');

Future<void> Function(WidgetTester t, Look look) _paused(List<String> paths) =>
    (t, look) async {
      for (final path in paths) {
        await goTo(t, path);
        expect(find.byType(PausedContentScreen), findsOneWidget, reason: path);
        await look('$path موقوف للمراجعة');
      }
    };

/// ذاكرة الهاتف لا تُقرأ.
Future<void> Function(WidgetTester t, Look look) _notRead(List<String> paths) =>
    (t, look) async {
      for (final path in paths) {
        storage = Storage.broken;
        await goTo(t, path);
        expect(key('read_again'), findsOneWidget, reason: path);
        await look('$path لا تُقرأ');
        storage = Storage.works;
      }
    };

/// ذاكرة الهاتف ممتلئة: ما يقوله لولي الأمر، ورمز لا يُقرأ، ومناسبة ليست هنا.
Future<void> _fullPhone(WidgetTester t, Look look) async {
  storage = Storage.full;
  await goTo(t, '/parent/dashboard');
  expect(key('no_room'), findsOneWidget);
  await look('لوحة ولي الأمر والهاتف ممتلئ');
  storage = Storage.broken;
  await goTo(t, '/parent');
  for (final d in ['1', '2', '3', '4']) {
    await t.ensureVisible(key('key_$d'));
    await t.tap(key('key_$d'));
    await t.pump();
  }
  await settle(t);
  expect(find.textContaining('تعذّرت قراءة الرمز'), findsOneWidget);
  await look('رمز لا يُقرأ');
  storage = Storage.works;
  await goTo(t, '/occasion/none');
  expect(key('occasion_unavailable'), findsOneWidget);
  await look('مناسبة ليست هنا');
}

/// الإشعار فوق صفحة لا تُمرَّر: يُنظر إليه كله قبل أن يذهب وحده.
Future<void> _notice(WidgetTester t, Look look) async {
  await goTo(t, '/occasion/none');
  AppDatabase.instance.notSaved.value++;
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  await look('إشعار أن لا شيء يُحفظ');
  expect(key('save_notice'), findsOneWidget);
}

/// «سمّعني» يقول [why] لمن ضغط «سجّل»، أو بعد أن ضغط «إيقاف».
Future<void> Function(WidgetTester t, Look look) _said(String why,
        {bool stop = false}) =>
    (t, look) async {
      await goTo(t, '/recite/112');
      await _press(t, 'recite_record', stop ? _listening : key(why));
      if (stop) await _press(t, 'recite_record', key(why));
      await look('سمّعني: $why');
    };

final _listening = find.textContaining('أسمعك');

/// يضغط [button]، وينتظر [then]: الملفات تُكتب خارج ما ينتظره [settle].
Future<void> _press(WidgetTester t, String button, Finder then) async {
  await t.ensureVisible(key(button));
  await t.tap(key(button));
  await sees(t, then);
  await settle(t);
}

/// يسجّل السورة آية آية، ويقيّم نفسه، ثم يسمعها كلها بصوته.
Future<void> _ownVoice(WidgetTester t, Look look) async {
  await goTo(t, '/recite/112');
  for (var ayah = 1; ayah <= 4; ayah++) {
    await _press(t, 'recite_record', _listening);
    if (ayah == 1) await look('سمّعني: يسجّل');
    await _press(t, 'recite_record', key('recite_star_1'));
    if (ayah == 1) await look('سمّعني: سجّل');
    await _press(t, 'recite_star_${ayah == 1 ? 2 : 3}', key('recite_feedback'));
    await look('سمّعني: قيّم الآية $ayah');
    if (ayah < 4) await _press(t, 'recite_next', key('recite_record'));
  }
}

/// ميكروفون يسمع الطفل، أو مشغول، أو لا يصله صوت.
class _Mic implements VoiceRecorder {
  _Mic({this.busy = false, this.heard = true});

  final bool busy, heard;
  String? _path;

  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<void> start(String path) async =>
      busy ? throw StateError('busy') : _path = path;
  @override
  Future<void> stop() async {
    // ما يكتبه أندرويد في آخر كل تسجيل كامل.
    if (heard) File(_path!).writeAsStringSync('moov');
  }

  @override
  Future<void> dispose() async {}
}

List<Override> _mic(_Mic mic, {bool room = true}) => [
      voiceRecorderProvider.overrideWithValue(mic),
      if (!room) recitationStoreProvider.overrideWithValue(_NoRoom()),
    ];

class _NoRoom extends RecitationStore {
  _NoRoom() : super(baseDir: () async => Directory.systemTemp.createTempSync());

  @override
  Future<bool> hasRoom() async => false;
}

/// ما يحتاج نص سورة لم يُحمَّل بعد، ولا إنترنت.
Future<void> Function(WidgetTester t, Look look) _noSurah(int age) =>
    (t, look) async {
      internet = false;
      for (final (path, buttons) in switch (age) {
        3 => const [
            ('/lesson/bs_s041_q', ['listen_button', 'next_button']),
          ],
        6 => const [
            ('/lesson/a2_s009_q', <String>[]),
            ('/recite/112', []),
            ('/hifz/112', []),
            ('/story/s_nuh', ['story_next', 'story_next']),
          ],
        _ => const [
            ('/lesson/tj_n_05', <String>[]),
            ('/review/quiz/112', []),
          ],
      }) {
        await goTo(t, path);
        for (final button in buttons) {
          await sees(t, key(button));
          await t.tap(key(button));
          await settle(t);
        }
        expect(find.byType(SurahMissing), findsOneWidget, reason: path);
        await look('$path بلا إنترنت');
      }
    };
