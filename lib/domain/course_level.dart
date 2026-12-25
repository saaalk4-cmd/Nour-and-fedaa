import 'age_band.dart';

/// مستويات منهج براق بالترتيب: كل مستوى سنة دراسية، والطفل ينتقل
/// للي بعده لما يخلّص مستواه، من غير ما يستنى عيد ميلاده.
enum CourseLevel {
  // بعد الشرطة واصل لا يُرى: لا ينقسم السطر بين العددين.
  buraemSmall('buraem_small', AgeBand.buraem, 'براعم صغار (2–\u200D3)'),
  buraem('buraem', AgeBand.buraem, 'براعم (3–\u200D4)'),
  atfal('atfal', AgeBand.atfal, 'أطفال 1'),
  atfal2('atfal2', AgeBand.atfal, 'أطفال 2'),
  nashia('nashia', AgeBand.nashia, 'ناشئة 1'),
  nashia2('nashia2', AgeBand.nashia, 'ناشئة 2'),
  murahiqun('murahiqun', AgeBand.murahiqun, 'مراهقون 1'),
  murahiqun2('murahiqun2', AgeBand.murahiqun, 'مراهقون 2');

  const CourseLevel(this.key, this.band, this.label);

  /// اسم ملف المنهج: assets/content/sessions/<key>.json
  final String key;
  final AgeBand band;
  final String label;

  /// المستوى اللي بعده (null = آخر مستوى).
  CourseLevel? get next => index + 1 < values.length ? values[index + 1] : null;

  static CourseLevel? byKey(String? key) {
    for (final l in values) {
      if (l.key == key) return l;
    }
    return null;
  }

  /// أول مستوى للفئة على قد السن: البراعم تحت 3 سنين ياخدوا «براعم صغار»،
  /// وباقي الفئات تبدأ من مستواها الأول لأن التاني مبني عليه.
  static CourseLevel startFor(AgeBand band, int ageYears) => switch (band) {
        AgeBand.buraem => ageYears < 3 ? buraemSmall : buraem,
        AgeBand.atfal => atfal,
        AgeBand.nashia => nashia,
        AgeBand.murahiqun => murahiqun,
      };
}
