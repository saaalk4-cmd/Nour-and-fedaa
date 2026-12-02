import 'dart:convert';

import '../sync/cloud_store.dart';
import 'settings_repository.dart';

/// أنواع الخطأ التي يختار منها ولي الأمر.
const reportKinds = {
  'text': 'خطأ في النص',
  'audio': 'خطأ في الصوت',
  'answer': 'إجابة غير صحيحة',
  'other': 'شيء آخر',
};

/// بلاغات ولي الأمر عن أخطاء في الدروس.
/// تُحفظ على الهاتف أولًا ثم تُرسل حين يتوفر الحساب والإنترنت، فلا يضيع بلاغ.
class ReportRepository {
  ReportRepository({SettingsRepository? settings})
      : _settings = settings ?? SettingsRepository();

  final SettingsRepository _settings;
  static const _key = 'pending_reports';

  Future<List<Map<String, dynamic>>> pending() async {
    final raw = await _settings.read(_key);
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  Future<void> _save(List<Map<String, dynamic>> list) =>
      _settings.write(_key, jsonEncode(list));

  Future<void> add({
    required String lessonId,
    required String lessonTitle,
    required String kind,
    String note = '',
    DateTime? now,
  }) async {
    final list = await pending();
    list.add({
      'lessonId': lessonId,
      'lessonTitle': lessonTitle,
      'kind': kind,
      'note': note.trim(),
      'reportedAt': (now ?? DateTime.now()).toIso8601String(),
    });
    await _save(list);
  }

  /// يرسل المعلّق، ويُبقي ما فشل إرساله للمرة القادمة. يعيد عدد ما أُرسل.
  Future<int> flush(CloudStore store, String uid) async {
    final list = await pending();
    final left = <Map<String, dynamic>>[];
    var sent = 0;
    for (final r in list) {
      try {
        await store.addReport(uid, r);
        sent++;
      } catch (_) {
        left.add(r);
      }
    }
    await _save(left);
    return sent;
  }
}
