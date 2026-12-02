import 'package:buraq/core/widgets/celebration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('every mascot pose has its image in the bundle', (t) async {
    for (final p in MascotPose.values) {
      final data = await DefaultAssetBundle.of(
              t.binding.rootElement!)
          .load(p.asset);
      expect(data.lengthInBytes, greaterThan(10000), reason: p.asset);
    }
  });
}
