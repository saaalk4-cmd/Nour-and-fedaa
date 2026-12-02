import 'package:buraq/domain/praise.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('praise is stable per key and varies across keys', () {
    expect(praiseFor('t_adab_food'), praiseFor('t_adab_food'));
    final seen = {for (var i = 0; i < 40; i++) praiseFor('session_$i')};
    expect(seen.length, greaterThan(3));
    expect(praises, contains(praiseFor('x')));
  });
}
