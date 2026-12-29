import 'package:buraq/data/models/parent_account.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

void main() {
  useWholeApp();

  testWidgets('a page that is not there brings the family to the start',
      (t) async {
    await openApp(t, 6, DateTime(2026, 12, 6, 10),
        shows: find.byType(HomeScreen),
        also: [
          accountProvider.overrideWith((_) async =>
              const ParentAccount(method: SignInMethod.email, email: 'a@b.c')),
        ]);
    await goTo(t, '/stories');
    await goTo(t, '/no-such-page');
    // صفحة المكتبة نفسها إنجليزية وفيها كلام للمبرمجين.
    final theirs = find.textContaining('Page Not Found').evaluate().length;
    await until(t, () => find.byType(HomeScreen).evaluate().isNotEmpty);
    await settle(t);
    final home = find.byType(HomeScreen).evaluate().length;
    await closeApp(t);
    expect((theirs, home), (0, 1));
  }, timeout: const Timeout(Duration(seconds: 60)));
}
