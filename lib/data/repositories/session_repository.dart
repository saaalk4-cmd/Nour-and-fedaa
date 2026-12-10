import 'package:flutter/services.dart';

import '../../domain/age_band.dart';
import '../../domain/course_level.dart';
import '../../domain/course_session.dart';
import '../models/child.dart';

/// منهج السنة لكل فئة: assets/content/sessions/<band>.json. فئة بلا ملف = بلا منهج بعد.
class SessionRepository {
  SessionRepository({AssetBundle? bundle, Set<String> paused = const {}})
      : _bundle = bundle ?? rootBundle,
        _paused = paused;

  final AssetBundle _bundle;
  final _cache = <String, List<CourseSession>>{};

  /// دروس أوقفها فريق براق مؤقتًا (ContentPause): تُحذف من الحصص.
  final Set<String> _paused;

  /// منهج الفئة (المستوى الأكبر فيها).
  Future<List<CourseSession>> forBand(AgeBand band) => _load(band.name);

  /// منهج الطفل نفسه: منهج المستوى اللي هو فيه دلوقتي.
  Future<List<CourseSession>> forChild(Child c, {DateTime? now}) =>
      forLevel(c.course(now: now));

  /// منهج مستوى بعينه (فاضي لو المستوى لسه ما اتكتبش).
  Future<List<CourseSession>> forLevel(CourseLevel level) => _load(level.key);

  Future<List<CourseSession>> _load(String key) async {
    final all = _cache[key] ??= await _read(key);
    return _paused.isEmpty ? all : [for (final s in all) s.without(_paused)];
  }

  Future<List<CourseSession>> _read(String key) async {
    String raw;
    try {
      raw = await _bundle.loadString('assets/content/sessions/$key.json');
    } catch (_) {
      return const [];
    }
    return CourseSession.listFromJsonString(raw);
  }
}

/// اسم ملف المنهج لأول مستوى في الفئة على قد السن.
String courseKeyFor(AgeBand band, int ageYears) =>
    CourseLevel.startFor(band, ageYears).key;
