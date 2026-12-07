/// حديقة الطفل: كل 5 نجوم تنمو نبتة من بذرة إلى زهرة، وتزورها
/// مخلوقات عند محطات معيّنة. منطق خالص بلا واجهة.
class GardenPlant {
  const GardenPlant(this.kind, this.growth);

  /// رمز النبتة حين تكتمل.
  final String kind;

  /// النجوم التي جمعتها هذه النبتة (0–[GardenState.starsPerPlant]).
  final int growth;

  bool get bloomed => growth >= GardenState.starsPerPlant;

  /// ما يُرسم الآن: بذرة، برعم، شتلة، ثم النبتة كاملة.
  String get glyph => bloomed
      ? kind
      : growth >= 3
          ? '🌿'
          : growth >= 1
              ? '🌱'
              : '🟤';
}

class GardenState {
  const GardenState({required this.plants, required this.visitors});

  static const starsPerPlant = 5;

  /// أقصى عدد للنباتات المعروضة (بعده تكتمل الحديقة).
  static const maxPlants = 24;

  static const kinds = ['🌷', '🌻', '🌳', '🌸', '🍎', '🌼', '🌴', '🍋'];

  /// المخلوقات الزائرة ومتى تأتي.
  static const milestones = <(int, String)>[
    (10, '🐝'),
    (25, '🦋'),
    (50, '🐦'),
    (100, '⛲'),
    (150, '🐇'),
  ];

  final List<GardenPlant> plants;
  final List<String> visitors;

  bool get complete =>
      plants.length == maxPlants && plants.every((p) => p.bloomed);

  int get bloomed => plants.where((p) => p.bloomed).length;

  /// النجوم الباقية حتى تتفتح النبتة التالية (0 إن اكتملت الحديقة).
  int get toNextBloom {
    final growing = plants.where((p) => !p.bloomed);
    return growing.isEmpty ? 0 : starsPerPlant - growing.first.growth;
  }

  factory GardenState.fromStars(int stars) {
    final s = stars < 0 ? 0 : stars;
    final full = s ~/ starsPerPlant;
    final rest = s % starsPerPlant;
    final plants = <GardenPlant>[
      for (var i = 0; i < full && i < maxPlants; i++)
        GardenPlant(kinds[i % kinds.length], starsPerPlant),
      if (full < maxPlants) GardenPlant(kinds[full % kinds.length], rest),
    ];
    return GardenState(
      plants: plants,
      visitors: [
        for (final (at, v) in milestones)
          if (s >= at) v
      ],
    );
  }
}
