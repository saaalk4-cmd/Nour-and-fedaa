/// من يكتب والكيبورد مفتوح: نصف الهاتف الصغير تحت الحروف، وما بقي يكفيه. يرى السطر
/// الذي يكتبه، ويصل إلى ما ينهيه، ولو كبّر الخط إلى آخره.
library;

import 'package:buraq/core/widgets/said.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/asked.dart';
import 'helpers/whole_app.dart';

/// هاتف صغير، والشاشة التي تبقى منه لمن كبّر «حجم العرض» إلى آخره. ومع كل منهما
/// كيبورده: نحو 44% من طول الشاشة.
const _phones = [(Size(360, 640), 280.0), (Size(320, 568), 250.0)];

/// مكان يُكتب فيه: صفحته، وما يفتحه منها ([open])، وخاناته، والزر الذي ينهي الكتابة.
class _Place {
  const _Place(this.path, this.fields, this.button, {this.age = 9, this.open});

  final String path;
  final Map<String, String> fields;
  final Finder button;
  final int age;
  final String? open;
}

final _places = {
  'the account': _Place(
    '/onboarding/account',
    {
      'email_field': 'parent.with.a.long.name@example.com',
      'password_field': 'secret12',
    },
    find.text('إنشاء الحساب'),
  ),
  'the forgotten PIN': _Place(
    '/forgot-pin',
    {'account_password': 'secret12'},
    key('confirm_account'),
  ),
  'deleting the account': _Place(
    '/parent/about',
    {'delete_password': 'secret12'},
    key('confirm_delete_account'),
    open: 'delete_account',
  ),
  'a mistake in a lesson': _Place(
    '/parent/report/:child',
    {'report_note': 'في السؤال الثاني خطأ\nوالصوت لا يطابقه\nوشكرًا'},
    key('report_send'),
    open: 'report_problem_0',
  ),
  'the sources': _Place(
    '/parent/sources',
    {'sources_search': 'الوضوء'},
    key('sources_count'),
  ),
  "the parent's reply": _Place(
    '/parent/questions/:child',
    {'reply_text_0': 'سؤال جميل\nنتكلم فيه الليلة\nبعد العشاء'},
    key('reply_send_0'),
    age: 13,
  ),
  "the teen's question": _Place(
    '/ask',
    {'ask_text': 'كيف أحافظ على الصلاة\nفي المدرسة\nمع أصحابي؟'},
    key('ask_send'),
    age: 13,
  ),
  "the teen's goal": _Place(
    '/goal',
    {'goal_text': 'أصلّي السنن الرواتب كل يوم'},
    key('goal_save'),
    age: 13,
    open: 'goal_kind_custom',
  ),
  "the teen's notebook": _Place(
    '/tadabbur',
    {
      'tadabbur_understood': 'فهمت أن الصبر\nمع الصلاة\nيعين على كل شيء',
      'tadabbur_act': 'سأصلي في وقتها\nكل يوم\nإن شاء الله',
    },
    key('tadabbur_save'),
    age: 13,
    open: 'tadabbur_add',
  ),
};

/// حتى تنتهي حركة الصفحة إلى ما يكتبه.
Future<void> _still(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// يفتح الهاتف كيبورده كما في أندرويد: من أسفل الشاشة شيئًا فشيئًا. و0 يغلقه.
Future<void> _keyboard(WidgetTester t, double high) async {
  final from = t.view.viewInsets.bottom;
  for (var i = 1; i <= 5; i++) {
    t.view.viewInsets = FakeViewPadding(bottom: from + (high - from) * i / 5);
    await t.pump(const Duration(milliseconds: 50));
  }
  await _still(t);
}

/// يصل إلى [what] في قائمة قد لا تكون بنته بعد.
Future<void> _reach(WidgetTester t, Finder what) async {
  if (what.evaluate().isEmpty) {
    await t.scrollUntilVisible(what, 150,
        scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(what);
  await _still(t);
}

/// هل السطر الذي يكتبه في [field] كله أمامه؟ من أعلى مؤشره إلى أسفله.
bool _seesItsLine(WidgetTester t, Finder field) {
  final text = t.state<EditableTextState>(
      find.descendant(of: field, matching: find.byType(EditableText)));
  final words = text.renderEditable;
  final line = words.getLocalRectForCaret(
      TextPosition(offset: text.textEditingValue.selection.extentOffset));
  return [line.top + 1, line.bottom - 1]
      .map((y) => words.localToGlobal(Offset(words.size.width / 2, y)))
      .every((dot) => _above(t, dot.dy) && _under(t, dot).contains(words));
}

/// فوق الكيبورد؟
bool _above(WidgetTester t, double y) =>
    y <= t.view.physicalSize.height - t.view.viewInsets.bottom;

/// هل [what] كله أمامه، من أعلاه إلى أسفله؟
bool _whole(WidgetTester t, Finder what) {
  final box = t.getRect(what), it = t.renderObject(what);
  return [
    box.topCenter + const Offset(0, 1),
    box.bottomCenter - const Offset(0, 1),
  ].every((dot) => _above(t, dot.dy) && _under(t, dot).contains(it));
}

/// ما تصل إليه لمسة في هذا الموضع.
Set<Object> _under(WidgetTester t, Offset dot) {
  final touched = HitTestResult();
  t.binding.hitTestInView(touched, dot, t.view.viewId);
  return {for (final h in touched.path) h.target};
}

void main() {
  useWholeApp();
  setUpAll(loadAppFont);

  for (final MapEntry(key: name, value: place) in _places.entries) {
    testWidgets('$name: what is written is seen, and its button is in reach',
        (t) async {
      final lost = <String>[];
      var at = '';
      final report = FlutterError.onError;
      FlutterError.onError =
          (d) => lost.add('$at: ${d.exceptionAsString().split('\n').first}');
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      try {
        await openApp(t, place.age, DateTime(2026, 12, 6, 10),
            shows: find.byType(HomeScreen),
            screen: _phones.first.$1,
            also: hisAccount(), first: () async {
          await aLesson();
          await app.read(settingsRepositoryProvider).write(
              QuestionBox.key(child),
              const QuestionBox([])
                  .ask('هل أصلي في البيت؟', DateTime(2026, 12, 5))
                  .encode());
        });
        for (final (screen, keyboard) in _phones) {
          for (final scale in [1.0, 2.0]) {
            t.view.physicalSize = screen;
            t.platformDispatcher.textScaleFactorTestValue = scale;
            await goTo(t, place.path.replaceAll(':child', '$child'));
            if (place.open case final open?) {
              await _reach(t, key(open));
              await t.tap(key(open));
              await settle(t);
            }
            for (final MapEntry(key: field, value: words)
                in place.fields.entries) {
              at = 'شاشة ${screen.width.round()} والخط ×$scale: $field';
              await _reach(t, key(field));
              await t.tap(key(field));
              await _keyboard(t, keyboard);
              await t.enterText(key(field), words);
              await _still(t);
              if (!_seesItsLine(t, key(field))) lost.add('$at: لا يرى سطره');
            }
            await _reach(t, place.button);
            if (place.button.hitTestable().evaluate().isEmpty ||
                !_above(t, t.getRect(place.button).bottom - 1)) {
              lost.add('$at: زره تحت الكيبورد');
            }
            await _keyboard(t, 0);
            await goTo(t, '/home');
          }
        }
        await closeApp(t);
      } finally {
        FlutterError.onError = report;
      }
      expect(lost, isEmpty, reason: lost.join('\n'));
    }, timeout: const Timeout(Duration(seconds: 90)));
  }

  final morning = DateTime(2026, 12, 6, 10);

  testWidgets(
      "the child's nickname is seen while it is written, and «التالي» after it",
      (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    for (final (screen, keyboard) in _phones) {
      for (final scale in [1.0, 2.0]) {
        final at = 'شاشة ${screen.width.round()} والخط ×$scale';
        t.view.physicalSize = screen;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        await goTo(t, '/onboarding/child');
        final name = find.byType(TextField);
        await _reach(t, name);
        await t.tap(name);
        await _keyboard(t, keyboard);
        await t.enterText(name, 'عبد الرحمن');
        await _still(t);
        expect(_seesItsLine(t, name), isTrue, reason: at);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await _keyboard(t, 0);
        expect(find.text('التالي').hitTestable(), findsOneWidget, reason: at);
        await goTo(t, '/home');
      }
    }
    await closeApp(t);
  });

  // وما يُقال له يأتي إليه مع الخانة التي يتكلم عنها، ولو كان في آخر الصفحة. وكلما سأل.
  testWidgets('«التالي» says what is still missing about the child, and where',
      (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, 9, morning, shows: find.byType(HomeScreen));
    for (final (screen, _) in _phones) {
      for (final scale in [1.0, 2.0]) {
        t.view.physicalSize = screen;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        app.read(childDraftProvider.notifier).state = const ChildDraft();
        await goTo(t, '/onboarding/child');
        Future<void> next(String says, Finder where) async {
          final page =
              t.state<ScrollableState>(find.byType(Scrollable).first).position;
          for (var again = 0; again < 2; again++) {
            page.jumpTo(page.maxScrollExtent);
            await t.tap(find.text('التالي'));
            await _still(t);
            for (final what in [find.widgetWithText(Said, says), where]) {
              expect(_whole(t, what), isTrue,
                  reason: 'شاشة ${screen.width.round()} والخط ×$scale: $what');
            }
          }
        }

        await next('اكتب لقبًا لطفلك أولًا', find.byType(TextField));
        await t.enterText(find.byType(TextField), 'نجمة');
        await _still(t);
        // لا يتحرك به شيء وهو يكتب.
        expect(find.byType(Said), findsNothing);
        await next(
            'اختر شهر الميلاد وسنته', find.byKey(const ValueKey('birth_year')));
        app.read(childDraftProvider.notifier).state = app
            .read(childDraftProvider)
            .copyWith(birthYear: DateTime.now().year - 6, birthMonth: 1);
        await settle(t);
        await t.tap(find.text('التالي'));
        await sees(t, find.text('تأكيد'));
        await goTo(t, '/home');
      }
    }
    await closeApp(t);
  });

  testWidgets('a thought is not saved without its surah, and it says so',
      (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(t, 13, morning, shows: find.byType(HomeScreen));
    for (final (screen, keyboard) in _phones) {
      for (final scale in [1.0, 2.0]) {
        t.view.physicalSize = screen;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        await goTo(t, '/tadabbur');
        await t.tap(key('tadabbur_add'));
        await settle(t);
        await _reach(t, key('tadabbur_act'));
        await t.tap(key('tadabbur_act'));
        await _keyboard(t, keyboard);
        await t.enterText(key('tadabbur_act'), 'سأصلي في وقتها');
        for (var again = 0; again < 2; again++) {
          await _reach(t, key('tadabbur_save'));
          await t.tap(key('tadabbur_save'));
          await _still(t);
          for (final what in [
            find.widgetWithText(Said, 'اختر السورة أولًا'),
            key('tadabbur_surah'),
          ]) {
            expect(_whole(t, what), isTrue,
                reason: 'شاشة ${screen.width.round()} والخط ×$scale: $what');
          }
        }
        expect(find.text('سأصلي في وقتها'), findsOneWidget);
        await _keyboard(t, 0);
        await goTo(t, '/home');
      }
    }
    await closeApp(t);
  });

  group('the account', () {
    Future<void> opens(WidgetTester t) => openApp(t, 9, morning,
        path: '/onboarding/account',
        shows: key('email_field'),
        screen: _phones.first.$1,
        also: hisAccount());

    /// الزر الذي في الكيبورد الآن.
    Object? button(WidgetTester t) =>
        (t.testTextInput.setClientArgs as Map?)?['inputAction'];

    bool writesIn(WidgetTester t, String field) => t
        .state<EditableTextState>(find.descendant(
            of: key(field), matching: find.byType(EditableText)))
        .widget
        .focusNode
        .hasFocus;

    testWidgets('is made without leaving the keyboard', (t) async {
      await opens(t);
      await _reach(t, key('email_field'));
      await t.tap(key('email_field'));
      await _keyboard(t, _phones.first.$2);
      expect(button(t), 'TextInputAction.next');
      t.testTextInput.enterText('parent@example.com');
      await t.testTextInput.receiveAction(TextInputAction.next);
      await _still(t);
      expect(writesIn(t, 'password_field'), isTrue);
      expect(_seesItsLine(t, key('password_field')), isTrue);
      expect(button(t), 'TextInputAction.done');
      t.testTextInput.enterText('secret12');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await _keyboard(t, 0);
      await sees(t, find.text('اختر رمزًا سريًا'));
      await closeApp(t);
    });

    // من زر «تم» في الكيبورد فيُغلق، أو من زر الصفحة وهو مفتوح.
    for (final fromKeyboard in [true, false]) {
      testWidgets(
          'says what is wrong in front of him, '
          '${fromKeyboard ? 'and the keyboard closed' : 'over the keyboard'}',
          (t) async {
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await opens(t);
        for (final (screen, keyboard) in _phones) {
          for (final scale in [1.0, 2.0]) {
            t.view.physicalSize = screen;
            t.platformDispatcher.textScaleFactorTestValue = scale;
            await goTo(t, '/home');
            await goTo(t, '/onboarding/account');
            await t.enterText(key('email_field'), 'parent');
            await _reach(t, key('password_field'));
            await t.tap(key('password_field'));
            await _keyboard(t, keyboard);
            await t.enterText(key('password_field'), 'secret12');
            if (fromKeyboard) {
              await t.testTextInput.receiveAction(TextInputAction.done);
              await _keyboard(t, 0);
            } else {
              await _reach(t, find.text('إنشاء الحساب'));
              await t.tap(find.text('إنشاء الحساب'));
              await _still(t);
            }
            expect(_whole(t, find.byType(Said)), isTrue,
                reason: 'شاشة ${screen.width.round()} والخط ×$scale');
            await _keyboard(t, 0);
          }
        }
        await closeApp(t);
      });
    }

    testWidgets('is kept by the phone, once it is accepted', (t) async {
      await opens(t);
      await t.showKeyboard(key('email_field'));
      // يعرض الهاتف البريد وكلمة المرور معًا.
      expect((t.testTextInput.setClientArgs!['fields'] as List?)?.length, 2);
      List<Object?> kept() => [
            for (final call in t.testTextInput.log)
              if (call.method == 'TextInput.finishAutofillContext')
                call.arguments
          ];
      Future<void> signsUp() async {
        await t.enterText(key('email_field'), 'parent@example.com');
        await t.enterText(key('password_field'), 'secret12');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await settle(t);
      }

      refuses('email-already-in-use');
      await signsUp();
      expect(find.byType(Said), findsOneWidget);
      expect(kept(), isEmpty);
      refuses('');
      await signsUp();
      expect(find.text('اختر رمزًا سريًا'), findsOneWidget);
      expect(kept().first, isTrue);
      await closeApp(t);
    });
  });

  testWidgets('a password is written hidden, and an eye shows it', (t) async {
    await openApp(t, 9, morning,
        shows: find.byType(HomeScreen),
        screen: _phones.first.$1,
        also: hisAccount());
    for (final (path, open, field) in const [
      ('/onboarding/account', null, 'password_field'),
      ('/forgot-pin', null, 'account_password'),
      ('/parent/about', 'delete_account', 'delete_password'),
    ]) {
      await goTo(t, path);
      if (open != null) {
        await _reach(t, key(open));
        await t.tap(key(open));
        await settle(t);
      }
      await _reach(t, key(field));
      await t.enterText(key(field), 'secret12');
      EditableText words() => t.widget<EditableText>(
          find.descendant(of: key(field), matching: find.byType(EditableText)));
      Future<void> tapsEye(String name) async {
        await t.tap(
            find.descendant(of: key(field), matching: find.byTooltip(name)));
        await _still(t);
      }

      expect(words().obscureText, isTrue, reason: field);
      await tapsEye('إظهار كلمة المرور');
      expect(words().obscureText, isFalse, reason: field);
      expect(words().controller.text, 'secret12');
      // ولا يتعلّمها الكيبورد ولا يصحّحها وهي ظاهرة.
      expect((words().enableSuggestions, words().autocorrect), (false, false));
      await tapsEye('إخفاء كلمة المرور');
      expect(words().obscureText, isTrue, reason: field);
    }
    await closeApp(t);
  });
}
