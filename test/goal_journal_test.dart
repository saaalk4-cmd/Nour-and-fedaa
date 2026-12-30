import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/domain/tadabbur.dart';
import 'package:buraq/features/recite/recite_screen.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> remove(String key) async => data.remove(key);
}

const _teen = Child(
    id: 5, nickname: 'يوسف', avatar: 'star', birthYear: 2013, birthMonth: 1);

void main() {
  final today = DateTime(2026, 12, 6);
  setUp(() => goalNow = () => today);
  tearDown(() => goalNow = DateTime.now);

  group('MonthlyGoal', () {
    test('lessons goal counts only this month\'s completed lessons', () {
      final g =
          MonthlyGoal(kind: GoalKind.lessons, target: 8, month: '2026-12');
      expect(
          g.progress(completedAt: [
            DateTime(2026, 12, 1),
            DateTime(2026, 12, 5),
            DateTime(2026, 11, 30),
            null,
          ], activeDays: const []),
          2);
      expect(g.title, 'أكمل 8 دروس هذا الشهر');
    });

    test('days goal counts distinct active days in the month', () {
      final g = MonthlyGoal(kind: GoalKind.days, target: 10, month: '2026-12');
      expect(
          g.progress(completedAt: const [], activeDays: [
            DateTime(2026, 12, 1),
            DateTime(2026, 12, 1, 18),
            DateTime(2026, 12, 3),
            DateTime(2026, 11, 29),
          ]),
          2);
    });

    test('custom goal checks in once a day and survives a round trip', () {
      var g = MonthlyGoal(
          kind: GoalKind.custom,
          target: 10,
          month: '2026-12',
          text: 'أصلي الضحى');
      g = g.checkIn(today).checkIn(today).checkIn(DateTime(2026, 12, 7));
      expect(g.checks, hasLength(2));
      final back = MonthlyGoal.decode(g.encode())!;
      expect(back.text, 'أصلي الضحى');
      expect(back.checkedOn(today), isTrue);
      expect(back.isFor(today), isTrue);
      expect(back.isFor(DateTime(2027, 1, 1)), isFalse);
    });

    test('bad data decodes to null', () {
      expect(MonthlyGoal.decode('x'), isNull);
      expect(
          MonthlyGoal.decode(
              '{"kind":"custom","target":5,"month":"2026-12","text":"  "}'),
          isNull);
    });
  });

  group('TadabburNotebook', () {
    TadabburEntry e(String u, [String a = '']) => TadabburEntry(
        surah: 112,
        surahTitle: 'سورة الإخلاص',
        date: today,
        understood: u,
        act: a);

    test('newest first, empty entries skipped, long text trimmed', () {
      var n = const TadabburNotebook([]).add(e('أولى')).add(e('  ', ' '));
      n = n.add(e('ثانية', 'x' * 3000));
      expect(n.entries.map((x) => x.understood), ['ثانية', 'أولى']);
      expect(n.entries.first.act.length, TadabburNotebook.maxChars);
      final back = TadabburNotebook.decode(n.encode());
      expect(back.entries, hasLength(2));
      expect(back.removeAt(0).entries.single.understood, 'أولى');
      expect(TadabburNotebook.decode('nope').entries, isEmpty);
    });
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Widget app(Widget home, _MemSettings s) => ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => _teen),
          selectedChildIdProvider.overrideWith((_) => _teen.id),
          settingsRepositoryProvider.overrideWithValue(s),
          reciteSurahsProvider.overrideWith(
              (_, __) async => [(surah: 112, title: 'سورة الإخلاص')]),
        ],
        child: MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: home),
        ),
      );

  testWidgets('teen picks a personal goal and checks in once today', (t) async {
    final s = _MemSettings();
    await t.pumpWidget(app(const GoalScreen(), s));
    await settle(t);
    await t.tap(find.byKey(const Key('goal_kind_custom')));
    await settle(t);
    await t.enterText(find.byKey(const Key('goal_text')), 'أقرأ وردي');
    await t.scrollUntilVisible(find.byKey(const Key('goal_save')), 200,
        scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('goal_target_15')));
    await t.tap(find.byKey(const Key('goal_save')));
    await settle(t);
    expect(find.text('أقرأ وردي'), findsOneWidget);
    expect(find.text('0 من 15'), findsOneWidget);

    await t.tap(find.byKey(const Key('goal_check_in')));
    await settle(t);
    expect(find.text('1 من 15'), findsOneWidget);
    expect(find.text('سجّلت إنجاز اليوم'), findsOneWidget);
    expect(MonthlyGoal.decode(s.data['goal_5'])!.checks, {'2026-12-06'});
  });

  testWidgets('the last day of the goal wins it', (t) async {
    final s = _MemSettings()
      ..data['goal_5'] = MonthlyGoal(
          kind: GoalKind.custom,
          target: 2,
          month: '2026-12',
          text: 'أقرأ وردي',
          checks: const {'2026-12-01'}).encode();
    await t.pumpWidget(app(const GoalScreen(), s));
    await settle(t);
    expect(find.byKey(const Key('goal_won')), findsNothing);
    await t.tap(find.byKey(const Key('goal_check_in')));
    await settle(t);
    expect(find.byKey(const Key('goal_won')), findsOneWidget);
  });

  testWidgets('last month\'s goal asks for a new one', (t) async {
    final s = _MemSettings()
      ..data['goal_5'] =
          MonthlyGoal(kind: GoalKind.days, target: 10, month: '2026-11')
              .encode();
    await t.pumpWidget(app(const GoalScreen(), s));
    await settle(t);
    expect(find.text('ما هدفك هذا الشهر؟'), findsOneWidget);
  });

  testWidgets('a private reflection is written, listed and deleted', (t) async {
    final s = _MemSettings();
    await t.pumpWidget(app(const TadabburScreen(), s));
    await settle(t);
    expect(find.byKey(const Key('tadabbur_private')), findsOneWidget);
    expect(find.byKey(const Key('tadabbur_empty')), findsOneWidget);

    await t.tap(find.byKey(const Key('tadabbur_add')));
    await settle(t);
    await t.tap(find.byKey(const Key('tadabbur_surah')));
    await settle(t);
    await t.tap(find.text('سورة الإخلاص').last);
    await settle(t);
    await t.enterText(
        find.byKey(const Key('tadabbur_understood')), 'الله واحد لا شريك له');
    await t.enterText(find.byKey(const Key('tadabbur_act')), 'أذكر الله');
    await settle(t);
    await t.ensureVisible(find.byKey(const Key('tadabbur_save')));
    await t.tap(find.byKey(const Key('tadabbur_save')));
    await settle(t);

    expect(find.byKey(const Key('tadabbur_entry_0')), findsOneWidget);
    expect(find.text('الله واحد لا شريك له'), findsOneWidget);
    expect(TadabburNotebook.decode(s.data['tadabbur_5']).entries, hasLength(1));

    await t.tap(find.byKey(const Key('tadabbur_delete_0')));
    await settle(t);
    await t.tap(find.byKey(const Key('tadabbur_delete_ok')));
    await settle(t);
    expect(find.byKey(const Key('tadabbur_entry_0')), findsNothing);
    expect(TadabburNotebook.decode(s.data['tadabbur_5']).entries, isEmpty);
  });

  testWidgets('home cards show goal progress and notebook count', (t) async {
    final s = _MemSettings()
      ..data['goal_5'] = MonthlyGoal(
          kind: GoalKind.custom,
          target: 10,
          month: '2026-12',
          text: 'هدف',
          checks: const {'2026-12-01', '2026-12-02'}).encode()
      ..data['tadabbur_5'] = const TadabburNotebook([])
          .add(TadabburEntry(
              surah: 1,
              surahTitle: 'الفاتحة',
              date: today,
              understood: 'خاطرة',
              act: ''))
          .encode();
    await t.pumpWidget(
        app(Material(child: ListView(children: const [TeenGrowthCards()])), s));
    await settle(t);
    expect(find.text('2 من 10'), findsOneWidget);
    expect(find.text('خاطرة واحدة'), findsOneWidget);
    // متجاورتان بطول واحد، وإن كان لواحدة منهما شريط.
    expect(t.getSize(find.byKey(const Key('open_goal'))).height,
        t.getSize(find.byKey(const Key('open_tadabbur'))).height);
    expect(AgeBand.murahiqun.minAge, 12);
  });
}
