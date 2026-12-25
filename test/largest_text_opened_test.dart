import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/every_screen.dart';
import 'helpers/large_text.dart';
import 'helpers/months_of_use.dart';
import 'helpers/whole_app.dart';

/// ما لا يظهر أول ما تُفتح الشاشة: خطوات الدرس كلها قبل حلّها وبعده، والنوافذ التي
/// يفتحها زر. بأكبر خط في الهاتف، كل كلمة فيها كاملة.
void main() {
  useWholeApp();

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age every step of a lesson reads well to its stars',
        (t) async {
      await readsWell(t, age, (look) async {
        for (final path in screensForAge(age)) {
          if (!path.startsWith('/lesson/')) continue;
          await playLesson(t, path.split('/').last, seen: look);
        }
      });
    });
  }

  testWidgets('the end of a story reads well', (t) async {
    await readsWell(t, 9, (look) async {
      await goTo(t, '/story/s_nuh');
      while (key('story_next_up').evaluate().isEmpty) {
        await t.tap(key('story_next'));
        await settle(t);
      }
      await look('آخر القصة');
    });
  });

  testWidgets('what a child picks in the garden reads well', (t) async {
    await readsWell(t, 9, first: () => monthsOfUse(CourseLevel.nashia2),
        (look) async {
      await goTo(t, '/garden');
      await t.tap(key('shop_${gardenShop.first.id}'));
      await settle(t);
      expect(find.textContaining('اشترِ'), findsOneWidget);
      await look('قطعة اختارها');
    });
  });

  testWidgets('every window a parent opens reads well', (t) async {
    await readsWell(t, 9, first: () => monthsOfUse(CourseLevel.nashia2),
        (look) async {
      for (final (path, button) in [
        ('/parent/about', 'ramadan_start_tile'),
        ('/parent/about', 'hijri_offset_tile'),
        ('/parent/about', 'sign_out'),
        ('/parent/about', 'delete_account'),
        ('/parent/dashboard', 'delete_$child'),
        ('/parent/report/$child', 'report_problem_0'),
        ('/parent/report/$child', 'level_certificate_nashia'),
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
    });
  });

  testWidgets('every window a child opens reads well', (t) async {
    await readsWell(t, 13, (look) async {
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
      await tap('tadabbur_surah', 'tadabbur_save');
      await t.tap(find.text('الأعلى').last);
      await settle(t);
      await type('tadabbur_understood', thought);
      await type('tadabbur_act', thought);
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
    });
  });
}
