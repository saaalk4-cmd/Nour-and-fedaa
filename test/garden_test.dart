import 'package:buraq/domain/garden.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no stars: one seed waiting', () {
    final g = GardenState.fromStars(0);
    expect(g.plants.single.glyph, '🟤');
    expect(g.toNextBloom, 5);
    expect(g.visitors, isEmpty);
  });

  test('every five stars a plant blooms and the next one sprouts', () {
    final g = GardenState.fromStars(13);
    expect(g.bloomed, 2);
    expect(g.plants.map((p) => p.glyph), ['🌷', '🌻', '🌿']);
    expect(g.toNextBloom, 2);
    expect(g.visitors, ['🐝']);
  });

  test('the garden fills up and stays complete', () {
    final g = GardenState.fromStars(500);
    expect(g.plants.length, GardenState.maxPlants);
    expect(g.complete, isTrue);
    expect(g.toNextBloom, 0);
    expect(g.visitors.length, GardenState.milestones.length);
  });
}
