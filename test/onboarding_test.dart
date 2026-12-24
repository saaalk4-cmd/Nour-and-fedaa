import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/features/onboarding/add_child_screen.dart';
import 'package:buraq/features/onboarding/band_confirm_screen.dart';
import 'package:buraq/features/onboarding/welcome_screen.dart';
import 'package:buraq/features/onboarding/onboarding_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';

Future<void> _pump(WidgetTester t, Widget home,
    {ChildDraft? draft, Size size = const Size(432, 880)}) async {
  t.view.physicalSize = size * 2.5;
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      if (draft != null) childDraftProvider.overrideWith((_) => draft),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    ),
  ));
  await t.pump();
}

GoldButton _next(WidgetTester t) =>
    t.widget<GoldButton>(find.widgetWithText(GoldButton, 'التالي'));

void main() {
  setUpAll(loadAppFont);

  testWidgets('welcome screen greets and offers to start', (t) async {
    await _pump(t, const WelcomeScreen());
    expect(find.text('أهلًا بك في براق'), findsOneWidget);
    expect(find.text('رحلة تعلّم من سنتين إلى 14 سنة'), findsOneWidget);
    expect(find.text('ابدأ'), findsOneWidget);
  });

  // أول شاشة بعد التثبيت: زر البدء ظاهر بلا تمرير مهما قصرت الشاشة.
  for (final (label, w, h, scale) in [
    ('smallest phone', 320.0, 568.0, 1.0),
    ('small phone with bars', 360.0, 592.0, 1.0),
    ('small phone, large text', 360.0, 640.0, 1.5),
    ('sideways small tablet', 1024.0, 552.0, 1.0),
  ]) {
    testWidgets('$label: the start button is on the welcome screen', (t) async {
      t.view.physicalSize = Size(w * 2, h * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(
              textDirection: TextDirection.rtl,
              child: PhoneWidth(child: child!)),
        ),
        home: const WelcomeScreen(),
      ));
      await t.pump(const Duration(seconds: 2));
      expect(t.takeException(), isNull);
      final start = t.getRect(find.widgetWithText(GoldButton, 'ابدأ'));
      expect(start.bottom, lessThanOrEqualTo(h - 16));
      expect(start.height, greaterThan(50));
      // والعنوان ظاهر فوقه بلا تمرير.
      expect(
          t.getRect(find.text('أهلًا بك في براق')).bottom, lessThan(start.top));
    });
  }

  group('add child', () {
    testWidgets('next is disabled until everything is filled', (t) async {
      await _pump(t, const AddChildScreen());
      expect(_next(t).onPressed, isNull);
      expect(find.text('اللقب (ليس الاسم الحقيقي)'), findsOneWidget);
    });

    testWidgets('a valid draft enables next', (t) async {
      final y = DateTime.now().year - 5;
      await _pump(
        t,
        const AddChildScreen(),
        draft: ChildDraft(nickname: 'نجمة', birthYear: y, birthMonth: 1),
      );
      expect(_next(t).onPressed, isNotNull);
    });

    testWidgets('next is on screen without scrolling on a small phone',
        (t) async {
      await _pump(
        t,
        const AddChildScreen(),
        // 360×640 بعد شريط الحالة فوق وأزرار النظام تحت.
        size: const Size(360, 568),
        draft: ChildDraft(
            nickname: 'نجمة',
            birthYear: DateTime.now().year - 6,
            birthMonth: 1),
      );
      final next = find.widgetWithText(GoldButton, 'التالي').hitTestable();
      expect(next, findsOneWidget);
      expect(t.getRect(next).bottom, lessThanOrEqualTo(568));
    });

    testWidgets('a child under two is blocked with a gentle message',
        (t) async {
      final y = DateTime.now().year;
      await _pump(
        t,
        const AddChildScreen(),
        draft: ChildDraft(nickname: 'نجمة', birthYear: y, birthMonth: 1),
      );
      expect(_next(t).onPressed, isNull);
      expect(find.textContaining('من سنتين'), findsOneWidget);
    });

    testWidgets('a teen over fourteen is blocked', (t) async {
      final y = DateTime.now().year - 16;
      await _pump(
        t,
        const AddChildScreen(),
        draft: ChildDraft(nickname: 'س', birthYear: y, birthMonth: 1),
      );
      expect(_next(t).onPressed, isNull);
      expect(find.textContaining('حتى 14'), findsOneWidget);
    });
  });

  group('band confirm', () {
    testWidgets('suggests the band from the age', (t) async {
      final y = DateTime.now().year - 9;
      await _pump(
        t,
        const BandConfirmScreen(),
        draft: ChildDraft(nickname: 'ن', birthYear: y, birthMonth: 1),
      );
      expect(find.text('نقترح لطفلك مسار الناشئة'), findsOneWidget);
      expect(find.text('8 إلى 11 سنة — الناشئة'), findsOneWidget);
      expect(find.text('2 إلى 4 سنوات — البراعم'), findsOneWidget);
      expect(find.text('12 إلى 14 سنة — المراهقون'), findsOneWidget);
    });

    testWidgets('and names it in good Arabic', (t) async {
      await _pump(
        t,
        const BandConfirmScreen(),
        draft: ChildDraft(
            nickname: 'ن', birthYear: DateTime.now().year - 13, birthMonth: 1),
      );
      expect(find.text('نقترح لطفلك مسار المراهقين'), findsOneWidget);
    });
  });
}
