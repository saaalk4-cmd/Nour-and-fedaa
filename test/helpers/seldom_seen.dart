/// ما لا يراه الطفل إلا نادرًا، ولا يراه من يجرّب التطبيق: الهاتف بلا إنترنت، وآخر
/// كل لعبة، والميكروفون المشغول. لكل منها طريق إليه، يمشيه اختبار الخط الكبير
/// واختبار الوضوح.
library;

import 'package:buraq/core/widgets/paused_content.dart';
import 'package:buraq/core/widgets/surah_missing.dart';
import 'package:buraq/data/repositories/content_pause_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'whole_app.dart';

/// [name] كما يراه طفل عمره [age] في الساعة [hour]، بعد أن يُحفظ [first].
class Seldom {
  const Seldom(this.name, this.age, this.walk, {this.hour = 10, this.first});

  final String name;
  final int age, hour;
  final Future<void> Function()? first;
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
