import 'dart:convert';

import '../../domain/content_pause.dart';
import '../sync/cloud_store.dart';
import 'settings_repository.dart';

/// آخر نسخة وصلت من content/flags، محفوظة على الهاتف لتسري بلا إنترنت.
class ContentPauseRepository {
  ContentPauseRepository(this._settings);

  final SettingsRepository _settings;

  static const key = 'content_pause';

  /// المحفوظ على الهاتف (لا شيء موقوف لو مفيش نسخة أو تعذّرت القراءة).
  Future<ContentPause> cached() async {
    try {
      final raw = await _settings.read(key);
      if (raw == null || raw.isEmpty) return ContentPause.none;
      return ContentPause.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return ContentPause.none;
    }
  }

  /// يقرأ الوثيقة من السحابة ويحفظها. يرمي الخطأ لو مفيش اتصال، فيبقى المحفوظ.
  Future<ContentPause> refresh(CloudStore store) async {
    final p = ContentPause.fromJson(await store.contentFlags());
    await _settings.write(key, jsonEncode(p.toJson()));
    return p;
  }
}
