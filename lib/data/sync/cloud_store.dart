import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

/// ما يجمعه الطفل مع الأيام، على أي هاتف كان. كل درس وشارة منه بند وحده.
const collectedFields = {'progress', 'badges', 'review'};

/// ما يكتبه [data] في مستند الطفل، وما عداه يبقى كما هو: ما يجمعه الطفل يُضاف
/// بندًا بندًا، فلا يمحو هاتف درسًا رفعه هاتف آخر للأسرة ولم يصل إليه.
List<List<String>> childFields(Map<String, dynamic> data) => [
      for (final MapEntry(:key, :value) in data.entries)
        if (collectedFields.contains(key))
          for (final id in (value as Map<String, dynamic>).keys) [key, id]
        else
          [key]
    ];

/// يكتب [data] في [doc] كما تكتبه السحابة.
void addToChild(Map<String, dynamic> doc, Map<String, dynamic> data) {
  for (final path in childFields(data)) {
    final field = path.first;
    if (path case [_, final id]) {
      ((doc[field] ??= <String, dynamic>{}) as Map)[id] =
          (data[field] as Map)[id];
    } else {
      doc[field] = data[field];
    }
  }
}

/// التخزين السحابي لبيانات الأسرة. كل ولي أمر تحت parents/{uid} فقط
/// (انظر firestore.rules).
abstract class CloudStore {
  /// كما هي في السحابة الآن. وخطأ إن لم تُجب: ما حُفظ منها على الهاتف لا جديد فيه.
  Future<List<Map<String, dynamic>>> loadChildren(String uid);

  /// يضيف [data] إلى مستند الطفل ([childFields])، أو ينشئه.
  Future<void> saveChild(String uid, String cloudId, Map<String, dynamic> data);

  /// رُفع [badge] في هذا الوقت: يُحذف من المستند ويُكتب متى رُفع، فلا يعيده هاتف آخر
  /// ما زال عليه.
  Future<void> liftBadge(String uid, String cloudId, String badge, String at);
  Future<void> deleteChild(String uid, String cloudId);
  Future<Map<String, dynamic>?> loadSettings(String uid);
  Future<void> saveSettings(String uid, Map<String, dynamic> data);

  /// بلاغ من ولي الأمر عن خطأ في درس، يقرؤه المراجع من لوحة Firebase.
  Future<void> addReport(String uid, Map<String, dynamic> data);

  /// يحذف كل بيانات الأسرة من السحابة (عند حذف الحساب)، والبلاغات معها.
  Future<void> deleteAll(String uid);

  /// وثيقة content/flags: ما أوقفه فريق براق مؤقتًا (null = لا شيء موقوف).
  /// قراءة فقط لكل حساب مسجّل، والكتابة من لوحة Firebase فقط (firestore.rules).
  Future<Map<String, dynamic>?> contentFlags();
}

class FirestoreCloudStore implements CloudStore {
  FirestoreCloudStore({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _parent(String uid) =>
      _db.collection('parents').doc(uid);

  DocumentReference<Map<String, dynamic>> _child(String uid, String cloudId) =>
      _parent(uid).collection('children').doc(cloudId);

  static const _asked = GetOptions(source: Source.server);

  @override
  Future<List<Map<String, dynamic>>> loadChildren(String uid) async {
    final snap = await _parent(uid).collection('children').get(_asked);
    return snap.docs.map((d) => d.data()).toList();
  }

  @override
  Future<void> saveChild(
          String uid, String cloudId, Map<String, dynamic> data) =>
      _child(uid, cloudId).set(
          {...data, 'updated_at': FieldValue.serverTimestamp()},
          SetOptions(mergeFields: [
            for (final path in childFields(data)) FieldPath(path),
            'updated_at',
          ]));

  @override
  Future<void> liftBadge(String uid, String cloudId, String badge, String at) =>
      _child(uid, cloudId).update({
        FieldPath(['badges', badge]): FieldValue.delete(),
        FieldPath(['lifted', badge]): at,
      });

  @override
  Future<void> deleteChild(String uid, String cloudId) =>
      _child(uid, cloudId).delete();

  @override
  Future<Map<String, dynamic>?> loadSettings(String uid) async =>
      (await _parent(uid).get(_asked)).data();

  @override
  Future<void> saveSettings(String uid, Map<String, dynamic> data) =>
      _parent(uid).set(data, SetOptions(merge: true));

  @override
  Future<void> addReport(String uid, Map<String, dynamic> data) =>
      _parent(uid).collection('reports').add({
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<Map<String, dynamic>?> contentFlags() async =>
      (await _db.collection('content').doc('flags').get()).data();

  @override
  Future<void> deleteAll(String uid) async {
    final kids = await _parent(uid).collection('children').get();
    final reports = await _parent(uid).collection('reports').get();
    final batch = _db.batch();
    for (final d in [...kids.docs, ...reports.docs]) {
      batch.delete(d.reference);
    }
    batch.delete(_parent(uid));
    await batch.commit();
  }
}

/// تخزين في الذاكرة (للاختبارات).
class MemoryCloudStore implements CloudStore {
  final children = <String, Map<String, Map<String, dynamic>>>{};
  final settings = <String, Map<String, dynamic>>{};
  final reports = <String, List<Map<String, dynamic>>>{};

  /// وثيقة content/flags (null = غير موجودة).
  Map<String, dynamic>? flags;

  @override
  Future<Map<String, dynamic>?> contentFlags() async => flags;

  @override
  Future<void> addReport(String uid, Map<String, dynamic> data) async =>
      (reports[uid] ??= []).add(Map.of(data));

  /// نسخة كما تصل من السحابة، لا الأصل.
  @override
  Future<List<Map<String, dynamic>>> loadChildren(String uid) async => [
        for (final d in (children[uid] ?? const {}).values)
          jsonDecode(jsonEncode(d)) as Map<String, dynamic>
      ];

  @override
  Future<void> saveChild(
      String uid, String cloudId, Map<String, dynamic> data) async {
    final doc = (children[uid] ??= {})[cloudId] ??= {};
    addToChild(doc, jsonDecode(jsonEncode(data)) as Map<String, dynamic>);
  }

  @override
  Future<void> liftBadge(
      String uid, String cloudId, String badge, String at) async {
    final doc = children[uid]![cloudId]!;
    (doc['badges'] as Map?)?.remove(badge);
    ((doc['lifted'] ??= <String, dynamic>{}) as Map)[badge] = at;
  }

  @override
  Future<void> deleteChild(String uid, String cloudId) async =>
      children[uid]?.remove(cloudId);

  @override
  Future<Map<String, dynamic>?> loadSettings(String uid) async => settings[uid];

  @override
  Future<void> saveSettings(String uid, Map<String, dynamic> data) async =>
      (settings[uid] ??= {}).addAll(data);

  @override
  Future<void> deleteAll(String uid) async {
    children.remove(uid);
    settings.remove(uid);
    reports.remove(uid);
  }
}
