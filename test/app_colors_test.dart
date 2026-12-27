import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// ما يرسمه أندرويد من نفسه (النوافذ، والاختيار المحدّد، والقوائم) يأتي بلون صفحات
/// التطبيق الدافئ، لا بالبنفسجي الباهت الذي يختاره هو.
void main() {
  test('no colour that is chosen for us is colder than our pages', () {
    final c = AppTheme.light().colorScheme;
    final chosen = {
      'surface': c.surface,
      'surfaceDim': c.surfaceDim,
      'surfaceBright': c.surfaceBright,
      'surfaceContainerLowest': c.surfaceContainerLowest,
      'surfaceContainerLow': c.surfaceContainerLow,
      'surfaceContainer': c.surfaceContainer,
      'surfaceContainerHigh': c.surfaceContainerHigh,
      'surfaceContainerHighest': c.surfaceContainerHighest,
      'primaryContainer': c.primaryContainer,
      'secondaryContainer': c.secondaryContainer,
      'outline': c.outline,
      'outlineVariant': c.outlineVariant,
    };
    expect([
      for (final MapEntry(:key, :value) in chosen.entries)
        if (value.b > value.r) key
    ], isEmpty);
  });

  testWidgets('windows are the colour of the pages, under a bold title',
      (t) async {
    late BuildContext page;
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(builder: (context) {
        page = context;
        return const Scaffold();
      }),
    ));
    void isOurs(Type window) {
      final paper = find
          .descendant(of: find.byType(window), matching: find.byType(Material))
          .first;
      expect(t.widget<Material>(paper).color, AppColors.cream);
      final title = t.widget<RichText>(find.descendant(
          of: find.text('عنوان'), matching: find.byType(RichText)));
      expect(title.text.style!.fontWeight, FontWeight.w800);
      expect(title.text.style!.fontFamily, 'Baloo');
      expect(title.text.style!.color, AppColors.ink);
    }

    showDialog<void>(
        context: page, builder: (_) => const AlertDialog(title: Text('عنوان')));
    await t.pumpAndSettle();
    isOurs(AlertDialog);
    Navigator.pop(page);
    showDialog<void>(
        context: page,
        builder: (_) => const SimpleDialog(title: Text('عنوان')));
    await t.pumpAndSettle();
    isOurs(SimpleDialog);
    Navigator.pop(page);
    await t.pumpAndSettle();
    showModalBottomSheet<void>(
        context: page, builder: (_) => const SizedBox(height: 100));
    await t.pumpAndSettle();
    expect(
        t
            .widget<Material>(find
                .descendant(
                    of: find.byType(BottomSheet),
                    matching: find.byType(Material))
                .first)
            .color,
        AppColors.cream);
  });

  testWidgets('the PIN keys show on the page, in straight columns', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: PinEntry(onCompleted: (_) {})),
    ));
    final key = t.widget<Material>(find
        .ancestor(
            of: find.byKey(const ValueKey('key_5')),
            matching: find.byType(Material))
        .first);
    expect(key.color, isNot(AppColors.cream));
    expect((key.shape! as RoundedRectangleBorder).side.width, greaterThan(0));

    double middle(String key) =>
        t.getCenter(find.byKey(ValueKey('key_$key'))).dx;
    expect(middle('0'), middle('8'));
    expect(middle('back'), middle('9'));
  });
}
