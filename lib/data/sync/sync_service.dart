import 'dart:async';

import 'package:flutter/foundation.dart';

import '../db/app_database.dart';
import '../repositories/child_repository.dart';
import '../repositories/hifz_repository.dart';
import '../repositories/settings_repository.dart';
import 'child_snapshot.dart';
import 'cloud_store.dart';

/// مزامنة بيانات الأسرة مع السحابة. التطبيق يعمل محليًا دائمًا، والمزامنة
/// نسخة احتياطية ونقل بين الأجهزة: أي فشل (لا إنترنت مثلًا) لا يوقف شيئًا.
class SyncService {
  SyncService({
    required this.uid,
    required this.store,
    ChildSnapshot? snapshot,
    ChildRepository? children,
    SettingsRepository? settings,
  })  : _snap = snapshot ?? ChildSnapshot(),
        _children = children ?? ChildRepository(),
        _settings = settings ?? SettingsRepository();

  final String uid;
  final CloudStore store;
  final ChildSnapshot _snap;
  final ChildRepository _children;
  final SettingsRepository _settings;

  /// مستندات الأطفال كما في السحابة: ما وصل منها، وما أرسله هذا الهاتف بعده. وقبل
  /// أن تُجيب لا يُعرف ما فيها.
  Map<String, Map<String, dynamic>>? _there;
  var _settingsThere = false;

  /// متى وصل آخر جواب من السحابة.
  DateTime? _heard;

  /// ساعة الهاتف (تُبدَّل في الاختبارات).
  static DateTime Function() now = DateTime.now;

  /// هل مضى على آخر جواب ما يكفي ليكون على هاتف آخر جديد؟
  bool get isStale =>
      _heard == null || now().difference(_heard!) > const Duration(minutes: 10);

  /// يرسل ما فعله الطفل وليس في السحابة. و[chosen]: ومعه ما اختير له الآن من فئة أو
  /// مستوى أو نتيجة اختبار.
  Future<void> pushChild(int childId, {bool chosen = false}) async {
    final mine = await _snap.export(childId);
    if (mine == null) return;
    final id = mine['cloud_id'] as String, there = _there;
    final theirs = there == null ? null : there[id] ??= {};
    final news = ChildSnapshot.lacking(mine, theirs, chosen: chosen);
    if (news.isEmpty) return;
    final data = {'cloud_id': id, ...news};
    if (theirs != null) addToChild(theirs, data);
    await store.saveChild(uid, id, data);
  }

  /// رفع ولي الأمر ختم [surah]: يُرفع من السحابة أيضًا، فلا يعود منها.
  Future<void> unseal(int childId, int surah) async {
    final id = (await _children.byId(childId))?.cloudId;
    if (id == null) return;
    final badge = '${HifzRepository.sealPrefix}$surah';
    (_there?[id]?['badges'] as Map?)?.remove(badge);
    await store.liftBadge(
        uid, id, badge, DateTime.now().toUtc().toIso8601String());
  }

  Future<void> deleteChild(String cloudId) => store.deleteChild(uid, cloudId);

  Future<void> pushSettings() async {
    final (:limit, :off) = await _limits();
    _settingsThere = true;
    await store
        .saveSettings(uid, {'daily_limit_min': limit, 'sections_off': off});
  }

  Future<({int limit, List<String> off})> _limits() async {
    final states = await _settings.sectionStates();
    return (
      limit: await _settings.dailyLimitMinutes(),
      off: [
        for (final e in states.entries)
          if (!e.value) e.key
      ],
    );
  }

  /// يرفع كل ما على هذا الهاتف وليس في السحابة، بعد أن يعرف ما فيها.
  Future<void> pushAll() async {
    if (_there == null) await pull();
    for (final c in await _children.all()) {
      await pushChild(c.id);
    }
    if (!_settingsThere) await pushSettings();
  }

  Future<bool>? _pulling;

  /// يجلب بيانات الأسرة من السحابة ويدمجها محليًا. يعيد: هل وصل منها جديد؟
  Future<bool> pull() =>
      _pulling ??= _pull().whenComplete(() => _pulling = null);

  Future<bool> _pull() async {
    var news = false;
    final docs = [
      for (final d in await store.loadChildren(uid))
        if (d['cloud_id'] is String) ChildSnapshot.withoutLifted(d)
    ];
    for (final d in docs) {
      if (await _snap.merge(d)) news = true;
    }
    if (await _pullSettings()) news = true;
    _there = {for (final d in docs) d['cloud_id'] as String: d};
    _heard = now();
    return news;
  }

  Future<bool> _pullSettings() async {
    final before = await _limits();
    final s = await store.loadSettings(uid);
    _settingsThere = s != null;
    if (s == null) return false;
    final now = await _limits();
    // غيّرها ولي الأمر والجواب في الطريق: ما اختاره الآن أحدث.
    if (!_same(before, now)) return false;
    final theirs = (
      limit: (s['daily_limit_min'] as num?)?.toInt() ?? now.limit,
      off: ((s['sections_off'] as List?) ?? const []).cast<String>(),
    );
    if (_same(theirs, now)) return false;
    await _settings.setDailyLimitMinutes(theirs.limit);
    for (final id in SectionIds.all) {
      await _settings.setSectionEnabled(id, !theirs.off.contains(id));
    }
    return true;
  }

  static bool _same(({int limit, List<String> off}) a,
          ({int limit, List<String> off}) b) =>
      a.limit == b.limit && setEquals(a.off.toSet(), b.off.toSet());

  void pushChildInBackground(int childId, {bool chosen = false}) =>
      quietly(() => pushChild(childId, chosen: chosen));
  void pushSettingsInBackground() => quietly(pushSettings);
  void deleteChildInBackground(String cloudId) =>
      quietly(() => deleteChild(cloudId));
  void unsealInBackground(int childId, int surah) =>
      quietly(() => unseal(childId, surah));

  /// يشغّل عملية مزامنة بلا انتظار ولا إيقاف للتطبيق عند الفشل.
  static void quietly(Future<void> Function() op) {
    unawaited(AppDatabase.quietly(op).catchError((Object e) {
      debugPrint('sync failed (will retry later): $e');
    }));
  }
}
