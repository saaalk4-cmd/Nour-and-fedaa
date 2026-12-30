/// ما لا يظهر أول ما تُفتح الشاشة: خطوات الدرس كلها قبل حلّها وبعده، والنوافذ التي
/// يفتحها زر. يمرّ عليها اختبار الخط الكبير واختبار الوضوح، وكل منهما ينظر بعينه.
library;

import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/domain/ramadan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'every_screen.dart';
import 'whole_app.dart';

/// دروس عمر الطفل التي في [screensForAge]، خطوة خطوة إلى نجومها.
Future<void> itsLessons(WidgetTester t, int age, Look look) async {
  for (final path in screensForAge(age)) {
    if (!path.startsWith('/lesson/')) continue;
    await playLesson(t, path.split('/').last, seen: look);
  }
}

Future<void> endOfAStory(WidgetTester t, Look look) async {
  await goTo(t, '/story/s_nuh');
  while (key('story_next_up').evaluate().isEmpty) {
    await t.tap(key('story_next'));
    await settle(t);
  }
  await look('آخر القصة');
}

Future<void> pickedInTheGarden(WidgetTester t, Look look) async {
  await goTo(t, '/garden');
  await t.tap(key('shop_${gardenShop.first.id}'));
  await settle(t);
  expect(find.textContaining('اشترِ'), findsOneWidget);
  await look('قطعة اختارها');
}

/// لم يفتح الطفل التطبيق منذ كان في الفئة التي قبل فئة عمره [age].
Future<void> wasYounger(int age) {
  final before = AgeBand.values[bandForAge(age).index - 1];
  return app
      .read(settingsRepositoryProvider)
      .write('band_seen_$child', before.name);
}

/// ما يستقبله أول ما يفتحه وقد كبر ([wasYounger]).
Future<void> grownUp(WidgetTester t, Look look) async {
  await sees(t, key('graduation_continue'));
  await look('كبر الطفل');
}

/// جمعة في وسط رمضان 1448: في الرئيسية بطاقته، وتحدّي الجمعة.
final fridayInRamadan = DateTime(2027, 2, 19, 12);

/// رمضان: بطاقته في الرئيسية، ثم اليوم بلا عمل، وبأعماله كلها، ويوم مضى.
Future<void> inRamadan(WidgetTester t, Look look) async {
  await look('/home في رمضان');
  await goTo(t, '/ramadan');
  await look('/ramadan');
  for (final deed in RamadanDeed.values) {
    await t.scrollUntilVisible(key('deed_${deed.name}'), 100,
        scrollable: find.byType(Scrollable).first);
    await t.tap(key('deed_${deed.name}'));
    await settle(t);
  }
  await look('يوم رمضان بأعماله كلها');
  await t.scrollUntilVisible(key('moon_5'), 100,
      scrollable: find.byType(Scrollable).first);
  await t.tap(key('moon_5'));
  await settle(t);
  await look('يوم مضى من رمضان');
}

/// النوافذ التي يفتحها ولي الأمر.
Future<void> parentsWindows(WidgetTester t, Look look) async {
  for (final (path, button) in [
    ('/parent/about', 'ramadan_start_tile'),
    ('/parent/about', 'hijri_offset_tile'),
    ('/parent/about', 'sign_out'),
    ('/parent/about', 'delete_account'),
    ('/parent/dashboard', 'delete_$child'),
    ('/parent/report/$child', 'report_problem_0'),
    ('/parent/report/$child', 'level_certificate_nashia'),
    ('/parent/report/$child', 'art_mosque'),
    ('/parent/hifz/$child', 'juz_certificate'),
    ('/parent/hifz/$child', 'surah_certificate_112'),
    ('/parent/hifz/$child', 'unseal_112'),
  ]) {
    await goTo(t, '/who');
    await goTo(t, path);
    await t.scrollUntilVisible(key(button), 200,
        scrollable: find.byType(Scrollable).first);
    await t.pump();
    await t.tap(key(button));
    await settle(t);
    await look('$path ثم $button');
  }
  await goTo(t, '/onboarding/child');
  await t.enterText(find.byType(TextField), 'عبد الرحمن');
  await settle(t);
  await look('اسم الطفل كُتب');
}

/// النوافذ التي يفتحها الطفل.
Future<void> childsWindows(WidgetTester t, Look look) async {
  // قد يكون تحت آخر الشاشة.
  Future<void> bring(String name) async {
    if (key(name).evaluate().isEmpty) {
      await t.scrollUntilVisible(key(name), 200,
          scrollable: find.byType(Scrollable).first);
    }
    await t.ensureVisible(key(name));
    await t.pump();
  }

  // يلمس زر [name]، فيظهر [shows] وننظر إليه.
  Future<void> tap(String name, String shows) async {
    await bring(name);
    await t.tap(key(name));
    await settle(t);
    await bring(shows);
    await look('بعد $name');
  }

  Future<void> type(String name, String text) async {
    await bring(name);
    await t.enterText(key(name), text);
    await settle(t);
  }

  Future<void> pin(String digits) async {
    for (final d in digits.split('')) {
      await t.tap(find.byKey(ValueKey('key_$d')));
      await t.pump();
    }
    await settle(t);
    await look('بعد الرمز $digits');
  }

  const thought = 'فهمت أن الله يسمع دعائي في كل وقت، وسأدعوه كل يوم.';

  await goTo(t, '/hifz');
  await tap('hifz_112', 'sheet_seal');
  await tap('sheet_seal', 'key_cancel');
  await pin('9999');
  await pin('1234');
  await tap('hifz_party_done', 'hifz_112');
  await tap('hifz_112', 'sheet_name');

  await goTo(t, '/coloring/mosque');
  await t.tap(key('coloring_canvas'));
  await settle(t);
  await tap('coloring_clear', 'coloring_clear_yes');

  await goTo(t, '/tadabbur');
  await tap('tadabbur_add', 'tadabbur_save');
  await type('tadabbur_understood', thought);
  await type('tadabbur_act', thought);
  await tap('tadabbur_save', 'tadabbur_surah');
  expect(find.text('اختر السورة أولًا'), findsOneWidget);
  await tap('tadabbur_surah', 'tadabbur_save');
  await t.tap(find.text('الأعلى').last);
  await settle(t);
  await look('خاطرة كُتبت');
  await tap('tadabbur_save', 'tadabbur_delete_0');
  await tap('tadabbur_delete_0', 'tadabbur_delete_ok');

  await goTo(t, '/goal');
  await tap('goal_kind_custom', 'goal_text');
  await type('goal_text', 'أصلّي السنن الرواتب كل يوم');
  await tap('goal_save', 'goal_check_in');
  await tap('goal_check_in', 'goal_progress');
  await tap('goal_change', 'goal_text');

  await goTo(t, '/ask');
  await type('ask_text', 'لماذا نصوم رمضان؟');
  await tap('ask_send', 'question_delete_0');
  await tap('question_delete_0', 'question_delete_ok');
}
