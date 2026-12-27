import 'package:flutter_test/flutter_test.dart';

import 'helpers/whole_app.dart';

/// أدوات الاختبارات نفسها.
void main() {
  useWholeApp();

  testWidgets('settling waits for what is still being saved', (t) async {
    await openApp(t, 13, DateTime(2026, 12, 6, 12),
        path: '/ask', shows: key('ask_text'));
    slowness = const Duration(seconds: 3);
    addTearDown(() => slowness = Duration.zero);
    await t.enterText(key('ask_text'), 'لماذا نصوم رمضان؟');
    await settle(t);
    await t.tap(key('ask_send'));
    await settle(t);
    expect(key('question_delete_0'), findsOneWidget);
    slowness = Duration.zero;
    await closeApp(t);
  });
}
