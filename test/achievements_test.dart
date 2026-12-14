import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/features/home/achievements_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _show(WidgetTester t, Achievements a) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [achievementsProvider.overrideWith((_) async => a)],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const Directionality(
          textDirection: TextDirection.rtl, child: AchievementsScreen()),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a new child sees a welcoming empty state', (t) async {
    await _show(t, const Achievements());
    expect(find.byKey(const Key('achievements_empty')), findsOneWidget);
    expect(find.byKey(const Key('mascot')), findsOneWidget);
    // الشارات على الرفّ مقفولة حتى يستحقها الطفل.
    expect(find.text('أول درس'), findsOneWidget);
    expect(find.byKey(const Key('badge_locked_first_lesson')), findsOneWidget);
  });

  testWidgets('learned surahs, hadiths and units are listed by name',
      (t) async {
    await _show(
        t,
        const Achievements(
          stars: 24,
          streak: 5,
          surahs: ['سورة الإخلاص', 'سورة الكوثر'],
          hadiths: ['أدب العطاس'],
          units: ['أنا مسلم'],
          otherLessons: 7,
          earned: {'first_lesson', 'first_unit'},
        ));
    expect(find.text('24'), findsOneWidget);
    expect(find.text('📖 من القرآن (2)'), findsOneWidget);
    expect(find.text('سورة الكوثر'), findsOneWidget);
    expect(find.text('أدب العطاس'), findsOneWidget);
    expect(find.text('أنا مسلم'), findsOneWidget);
    expect(find.byKey(const Key('badge_earned_first_unit')), findsOneWidget);
    expect(find.byKey(const Key('badge_locked_full_course')), findsOneWidget);
    expect(find.text('2/8'), findsOneWidget);
    expect(find.byKey(const Key('achievements_empty')), findsNothing);
  });
}
