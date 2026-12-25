import 'dart:async';
import 'dart:io';

import 'package:buraq/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, of) in [('a screen', false), ('one child', true)]) {
    for (final fails in [false, true]) {
      test(
          'the data of $name, left before it is ready, is finished '
          'then forgotten${fails ? ', failing too' : ''}', () async {
        final gate = Completer<int>();
        var forgotten = false;
        Future<int> load(Ref ref) {
          ref.onDispose(() => forgotten = true);
          return gate.future;
        }

        final data = of
            ? screenDataFor<int, int>((ref, _) => load(ref))(7)
            : screenData<int>(load);
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.listen(data, (_, __) {}).close(); // فتح الشاشة وتركها
        await pumpEventQueue();
        expect(forgotten, isFalse);

        fails ? gate.completeError('قرص ممتلئ') : gate.complete(1);
        await pumpEventQueue();
        expect(forgotten, isTrue);
      });
    }
  }

  test('the data of every screen is made that way', () {
    final raw = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final _ in RegExp(r'FutureProvider\s*\.autoDispose')
              .allMatches(f.readAsStringSync()))
            f.path
    ];
    // تعريف screenData وscreenDataFor وحدهما.
    expect(raw, ['lib/data/providers.dart', 'lib/data/providers.dart']);
  });
}
