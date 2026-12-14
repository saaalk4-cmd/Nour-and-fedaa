import 'package:flutter/services.dart';

import '../../domain/occasions.dart';

/// يحمّل المناسبات من assets/content/occasions/occasions.json.
class OccasionRepository {
  OccasionRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const path = 'assets/content/occasions/occasions.json';

  final AssetBundle _bundle;
  List<Occasion>? _all;

  /// كل المناسبات، بما فيها المسودات (للمراجع في ركن الوالدين).
  Future<List<Occasion>> all() async =>
      _all ??= Occasion.listFromJsonString(await _bundle.loadString(path));
}
