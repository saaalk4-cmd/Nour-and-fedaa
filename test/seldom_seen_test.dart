import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';
import 'helpers/large_text.dart';
import 'helpers/seldom_seen.dart';
import 'helpers/whole_app.dart';

/// ما لا يُرى إلا نادرًا: بأكبر خط في الهاتف كل كلمة فيه كاملة، وكل كلمة وأيقونة تُرى
/// على ما خلفها.
void main() {
  useWholeApp();
  setUpAll(loadIconFont);

  for (final s in seldomSeen) {
    testWidgets('${s.name} reads well', (t) async {
      await readsWell(t, s.age, (look) => s.walk(t, look),
          first: s.first, day: s.day, also: s.also?.call() ?? const []);
    });

    testWidgets('${s.name} is clear', (t) async {
      await staysClear(t, s.age, s.hour, (look) => s.walk(t, look),
          first: s.first, day: s.day, also: s.also?.call() ?? const []);
    });
  }
}
