import 'package:flutter/services.dart';

import '../../domain/age_band.dart';
import '../../domain/course_session.dart';
import '../models/child.dart';

/// منهج السنة لكل فئة: assets/content/sessions/<band>.json. فئة بلا ملف = بلا منهج بعد.
class SessionRepository {
  SessionRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final _cache = <String, List<CourseSession>>{};

  /// منهج الفئة (المستوى الأكبر فيها).
  Future<List<CourseSession>> forBand(AgeBand band) => _load(band.name);

  /// منهج الطفل نفسه: البراعم دون الثالثة لهم مستوى «براعم صغار».
  Future<List<CourseSession>> forChild(Child c, {DateTime? now}) =>
      _load(courseKeyFor(c.band(now: now), c.ageYears(now: now)));

  Future<List<CourseSession>> _load(String key) async {
    final cached = _cache[key];
    if (cached != null) return cached;
    String raw;
    try {
      raw = await _bundle.loadString('assets/content/sessions/$key.json');
    } catch (_) {
      return _cache[key] = const [];
    }
    return _cache[key] = CourseSession.listFromJsonString(raw);
  }
}

/// اسم ملف المنهج: البراعم من سنتين لأقل من ثلاث سنوات يأخذون المستوى الأول.
String courseKeyFor(AgeBand band, int ageYears) =>
    band == AgeBand.buraem && ageYears < 3 ? 'buraem_small' : band.name;

/// اسم المستوى للعرض (null = الفئة مستوى واحد).
String? courseLevelLabel(AgeBand band, int ageYears) => band != AgeBand.buraem
    ? null
    : ageYears < 3
        ? 'براعم صغار (٢–٣)'
        : 'براعم (٣–٤)';

