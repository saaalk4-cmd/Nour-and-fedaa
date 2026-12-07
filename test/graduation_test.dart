import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/features/home/graduation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('graduation only when moving up from a band we saw before', () {
    expect(graduatedTo(null, AgeBand.atfal), isNull); // أول مرة: تسجيل فقط
    expect(graduatedTo('atfal', AgeBand.atfal), isNull);
    expect(graduatedTo('buraem', AgeBand.atfal), AgeBand.atfal);
    expect(graduatedTo('nashia', AgeBand.murahiqun), AgeBand.murahiqun);
    // ولي الأمر أعاد الطفل لفئة أصغر: بلا احتفال
    expect(graduatedTo('nashia', AgeBand.atfal), isNull);
  });

  testWidgets('graduation screen names the new band and can be closed',
      (t) async {
    final c = Child(
        id: 7,
        nickname: 'يوسف',
        avatar: 'star',
        birthYear: DateTime.now().year - 8,
        birthMonth: 1);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: GraduationScreen(child: c, band: AgeBand.nashia)),
      ),
    ));
    expect(find.text('كبرت يا يوسف!'), findsOneWidget);
    expect(find.text('أصبحت من الناشئة (8 إلى 11 سنوات)'), findsOneWidget);
    await t.tap(find.byKey(const Key('graduation_continue')));
    expect(container.read(graduationSeenProvider), {7});
  });
}
