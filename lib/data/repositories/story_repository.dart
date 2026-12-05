import 'package:flutter/services.dart';

import '../../domain/story.dart';

/// يحمّل القصص من assets/content/stories.
class StoryRepository {
  StoryRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  List<Story>? _all;

  /// كل القصص، بما فيها المسودات (للمراجع في ركن الوالدين).
  Future<List<Story>> all() async {
    final cached = _all;
    if (cached != null) return cached;
    final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
    final paths = manifest
        .listAssets()
        .where((a) =>
            a.startsWith('assets/content/stories/') && a.endsWith('.json'))
        .toList()
      ..sort();
    return _all = [
      for (final p in paths) Story.fromJsonString(await _bundle.loadString(p)),
    ];
  }

  Future<Story> byId(String id) async =>
      (await all()).firstWhere((s) => s.id == id);
}
