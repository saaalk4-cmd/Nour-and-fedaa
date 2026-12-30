import 'dart:io';

import 'package:buraq/core/widgets/friendly_error.dart';
import 'package:buraq/core/widgets/said.dart';
import 'package:buraq/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/asked.dart';
import 'helpers/whole_app.dart';

final _noon = DateTime(2026, 12, 6, 12);
final _no = find.byIcon(Icons.error_rounded);
final _yes = find.byIcon(Icons.check_circle_rounded);

void main() {
  useWholeApp();
  setUpAll(loadAppFont);

  testWidgets('what went wrong does not look like what was done', (t) async {
    await openApp(t, 9, _noon,
        path: '/forgot-pin',
        shows: key('account_password'),
        also: hisAccount());
    expect(find.byType(Said), findsNothing);

    await t.enterText(key('account_password'), 'secret1');
    await t.pump();
    refuses('wrong-password');
    await t.tap(key('confirm_account'));
    await settle(t);
    expect(find.widgetWithText(Said, 'البريد أو كلمة المرور غير صحيحة'),
        findsOneWidget);
    expect((_no.evaluate().length, _yes.evaluate().length), (1, 0));

    refuses('');
    await t.tap(key('forgot_password'));
    await settle(t);
    expect(find.textContaining('أرسلنا رابط'), findsOneWidget);
    expect((_no.evaluate().length, _yes.evaluate().length), (0, 1));
    await closeApp(t);
  });

  testWidgets('a short answer takes the place of the one before it', (t) async {
    await openApp(t, 9, _noon,
        path: '/achievements', shows: find.text('إنجازاتي'));
    final page = ScaffoldMessenger.of(t.element(find.byType(Scaffold).first));
    say(page, 'تعذّرت المشاركة، حاول مرة أخرى');
    await t.pumpAndSettle();
    expect(_no, findsOneWidget);
    say(page, 'تم تغيير الرمز', done: true);
    await t.pumpAndSettle();
    expect(find.text('تعذّرت المشاركة، حاول مرة أخرى'), findsNothing);
    expect(find.text('تم تغيير الرمز'), findsOneWidget);
    expect(_yes, findsOneWidget);
    await closeApp(t);
  });

  testWidgets('a list to pick from leaves the page behind it in sight',
      (t) async {
    await openApp(t, 9, _noon,
        path: '/onboarding/child',
        shows: find.byKey(const ValueKey('birth_year')),
        screen: const Size(360, 640));
    app.read(childDraftProvider.notifier).state =
        app.read(childDraftProvider).copyWith(birthYear: 2017);
    await settle(t);
    await t.tap(find.byKey(const ValueKey('birth_year')));
    await settle(t);
    final list = find
        .ancestor(of: find.text('2016'), matching: find.byType(ListView))
        .last;
    expect(t.getSize(list).height, lessThanOrEqualTo(640 * 0.6));
    await closeApp(t);
  });

  testWidgets('a part that could not be drawn still fits in its place',
      (t) async {
    for (final place in const [Size(360, 640), Size(320, 90), Size(90, 60)]) {
      await t.pumpWidget(Center(
          child: SizedBox.fromSize(size: place, child: const FriendlyError())));
      expect(t.takeException(), isNull, reason: '$place');
    }
  });

  testWidgets('a whole page that could not be drawn has the words of the app',
      (t) async {
    // لا Scaffold تحتها: كلام بلا شكله يرسمه أندرويد وتحته خطّان أصفران.
    await t.pumpWidget(const MaterialApp(home: FriendlyError()));
    final words = t.widget<RichText>(find.byType(RichText)).text.style!;
    expect(
        (words.fontFamily, words.decoration), ('Baloo', TextDecoration.none));
  });

  test('every answer and every list has the one shape of the app', () {
    final raw = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final (what, home) in const [
            ('SnackBar(', 'said.dart'),
            ('DropdownButton', 'pick_list.dart'),
          ])
            if (!f.path.endsWith(home) && f.readAsStringSync().contains(what))
              '${f.path}: $what',
    ];
    expect(raw, isEmpty);
  });
}
