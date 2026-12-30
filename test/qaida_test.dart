import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/app_text_scaler.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/qaida.dart';
import 'package:buraq/features/qaida/qaida_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/ink.dart';
import 'helpers/large_text.dart';

class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

const _kid = Child(
    id: 4, nickname: 'سلمى', avatar: 'star', birthYear: 2020, birthMonth: 1);

void main() {
  setUpAll(loadAppFont);

  test('28 letters and the letter forms use tatweel', () {
    expect(arabicLetters, hasLength(28));
    expect(letterForm('ب', LetterPosition.start), 'بـ');
    expect(letterForm('ب', LetterPosition.middle), 'ـبـ');
    expect(letterForm('ب', LetterPosition.end), 'ـب');
  });

  test('every round has 8 well-formed questions with distinct options', () {
    for (final s in QaidaStage.values) {
      for (var seed = 0; seed < 40; seed++) {
        final qs = buildQaidaRound(s, seed: seed);
        expect(qs, hasLength(8));
        for (final q in qs) {
          expect(q.options.toSet(), hasLength(q.options.length),
              reason: '${s.name} $seed ${q.options}');
          expect(q.options.length, 3);
          expect(q.answer, inInclusiveRange(0, 2));
        }
      }
    }
  });

  test('non-connecting letters never appear joined to the next letter', () {
    for (var seed = 0; seed < 60; seed++) {
      for (final q in buildQaidaRound(QaidaStage.forms, seed: seed)) {
        for (final o in [q.prompt, ...q.options]) {
          for (final l in nonConnectors) {
            expect(o.contains('$lـ'), isFalse, reason: o);
          }
        }
      }
    }
  });

  test('blend answers are the syllables joined in order', () {
    for (var seed = 0; seed < 20; seed++) {
      for (final q in buildQaidaRound(QaidaStage.blend, seed: seed)) {
        final parts = q.prompt.split('+').map((p) => p.trim()).join();
        expect(q.options[q.answer], parts);
      }
    }
  });

  test('a stage opens only after the one before is mastered (80%)', () {
    var p = const QaidaProgress({});
    expect(p.unlocked(QaidaStage.forms), isTrue);
    expect(p.unlocked(QaidaStage.harakat), isFalse);
    p = p.record(QaidaStage.forms, 6, 8);
    expect(p.unlocked(QaidaStage.harakat), isFalse);
    p = p.record(QaidaStage.forms, 7, 8);
    expect(p.unlocked(QaidaStage.harakat), isTrue);
    // نتيجة أقل لا تمحو الإتقان.
    p = p.record(QaidaStage.forms, 1, 8);
    expect(p.mastered(QaidaStage.forms), isTrue);
    final back = QaidaProgress.decode(p.encode());
    expect(back.bestOf(QaidaStage.forms), 7 / 8);
    expect(QaidaProgress.decode('x').best, isEmpty);
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Widget app(Widget home, _MemSettings s) => ProviderScope(
        overrides: [
          selectedChildProvider.overrideWith((_) async => _kid),
          selectedChildIdProvider.overrideWith((_) => _kid.id),
          settingsRepositoryProvider.overrideWithValue(s),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (c, page) => MediaQuery(
              data: MediaQuery.of(c).copyWith(
                  textScaler: AppTextScaler(MediaQuery.textScalerOf(c))),
              child: page!),
          home: Directionality(textDirection: TextDirection.rtl, child: home),
        ),
      );

  testWidgets('stage map locks later stages until mastery', (t) async {
    final s = _MemSettings();
    await t.pumpWidget(app(const QaidaScreen(), s));
    await settle(t);
    expect(find.text('ابدأ الآن'), findsOneWidget);
    expect(find.text('أتقن المرحلة السابقة أولًا'), findsNWidgets(2));
  });

  testWidgets('mastering stage one opens stage two', (t) async {
    final s = _MemSettings();
    s.data['qaida_4'] = const QaidaProgress({QaidaStage.forms: 0.875}).encode();
    await t.pumpWidget(app(const QaidaScreen(), s));
    await settle(t);
    expect(find.text('أفضل نتيجة: 7 من 8'), findsOneWidget);
    expect(find.text('أجب صحيحًا عن 7 من 8 لتُفتح المرحلة التالية'),
        findsOneWidget);
    // النسبة المئوية ليست لغة من يتعلّم حروفه.
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('أتقن المرحلة السابقة أولًا'), findsOneWidget);
  });

  /// يصيب في أول [right] أسئلة، ويخطئ فيما بعدها.
  Future<void> play(WidgetTester t, {required int right}) async {
    final qs = buildQaidaRound(QaidaStage.forms, seed: 3);
    for (final (i, q) in qs.indexed) {
      final j = i < right ? q.answer : (q.answer + 1) % 3;
      await t.tap(find.byKey(Key('qaida_option_$j')));
      await settle(t);
      await t.tap(find.byKey(const Key('qaida_next')));
      await settle(t);
    }
  }

  testWidgets('a perfect round masters the stage and saves it', (t) async {
    final s = _MemSettings();
    await t.pumpWidget(
        app(const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3), s));
    await settle(t);
    await play(t, right: 8);
    expect(find.text('8 من 8'), findsOneWidget);
    expect(
        find.text('أتقنت هذه المرحلة! فُتحت المرحلة التالية'), findsOneWidget);
    expect(QaidaProgress.decode(s.data['qaida_4']).unlocked(QaidaStage.harakat),
        isTrue);
  });

  testWidgets('a weak round encourages another try and keeps it locked',
      (t) async {
    final s = _MemSettings();
    await t.pumpWidget(
        app(const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3), s));
    await settle(t);
    await play(t, right: 0);
    expect(find.text('0 من 8'), findsOneWidget);
    // لا يقال «اقتربت» لمن لم يصب شيئًا.
    expect(find.text('لا بأس! حاول مرة أخرى لتصل إلى 7 من 8'), findsOneWidget);
    expect(QaidaProgress.decode(s.data['qaida_4']).unlocked(QaidaStage.harakat),
        isFalse);
  });

  testWidgets('a child who came close is told how many more he needs',
      (t) async {
    await t.pumpWidget(app(
        const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3),
        _MemSettings()));
    await settle(t);
    await play(t, right: 6);
    expect(find.text('6 من 8'), findsOneWidget);
    expect(find.text('اقتربت! حاول مرة أخرى لتصل إلى 7 من 8'), findsOneWidget);
  });

  testWidgets('the score stands clear of its ring, even in very large text',
      (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(app(
        const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3),
        _MemSettings()));
    await settle(t);
    await play(t, right: 8);
    for (final text in [1.0, 1.3, 2.0]) {
      t.platformDispatcher.textScaleFactorTestValue = text;
      await settle(t);
      final ring = find.byType(CircularProgressIndicator);
      final hole = t.getSize(ring).width -
          t.widget<CircularProgressIndicator>(ring).strokeWidth!;
      expect(t.getRect(find.byKey(const Key('qaida_score'))).width,
          lessThan(hole - 24),
          reason: '×$text');
    }
  });

  testWidgets(
      'the lantern shows the right answer after a miss and cheers a hit',
      (t) async {
    final s = _MemSettings();
    await t.pumpWidget(
        app(const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3), s));
    await settle(t);
    final qs = buildQaidaRound(QaidaStage.forms, seed: 3);
    expect(find.text('1/8'), findsOneWidget);
    expect(find.text(qs[0].instruction), findsOneWidget);
    await t.tap(find.byKey(Key('qaida_option_${(qs[0].answer + 1) % 3}')));
    await settle(t);
    expect(find.text('الإجابة الصحيحة باللون الأخضر'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);
    await t.tap(find.byKey(const Key('qaida_next')));
    await settle(t);
    expect(find.text('2/8'), findsOneWidget);
    await t.tap(find.byKey(Key('qaida_option_${qs[1].answer}')));
    await settle(t);
    expect(find.text('أحسنت!'), findsOneWidget);
    expect(find.text('أحسنت! التالي'), findsOneWidget);
  });

  testWidgets('the places of a shape are named at one size, as large as asked',
      (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final places = LetterPosition.values.map(positionLabel).toList();
    await t.pumpWidget(app(
        const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3),
        _MemSettings()));
    await settle(t);
    for (final q in buildQaidaRound(QaidaStage.forms, seed: 3)
        .takeWhile((q) => !q.options.contains(places.first))) {
      await t.tap(find.byKey(Key('qaida_option_${q.answer}')));
      await settle(t);
      await t.tap(find.byKey(const Key('qaida_next')));
      await settle(t);
    }
    Future<double> size(Size screen, double text) async {
      t.view.physicalSize = screen;
      t.platformDispatcher.textScaleFactorTestValue = text;
      await settle(t);
      expect(spoiledText(t), isEmpty, reason: '$screen ×$text');
      final shown = textSizes(t);
      final one = {for (final p in places) shown[p]!.toStringAsFixed(1)};
      expect(one, hasLength(1), reason: '$screen ×$text: $one');
      final tall = {for (final p in places) t.getSize(find.text(p)).height};
      expect(tall, hasLength(1), reason: '$screen ×$text: عدد السطور');
      return shown[places.first]!;
    }

    const phone = Size(360, 640), narrow = Size(320, 568);
    final usual = await size(phone, 1);
    expect(usual, greaterThan(15));
    expect(await size(phone, 1.3), greaterThan(usual * 1.15));
    expect(await size(phone, 2), greaterThan(usual * 1.25));
    expect(await size(narrow, 1), greaterThan(13));
    expect(await size(narrow, 2), greaterThan(22));
  });

  testWidgets('the letter and its mark stay inside their card', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (stage, prompt) in [
      (QaidaStage.harakat, 'فُ'),
      (QaidaStage.harakat, 'فْ'),
      (QaidaStage.harakat, 'يِ'),
      (QaidaStage.blend, 'قَ  +  رَ  +  أَ'),
    ]) {
      final seed = [for (var i = 0; i < 2000; i++) i].firstWhere(
          (i) => buildQaidaRound(stage, seed: i).first.prompt == prompt);
      for (final (screen, text) in [
        (const Size(360, 640), 1.0),
        (const Size(320, 568), 2.0),
      ]) {
        t.view.physicalSize = screen;
        t.platformDispatcher.textScaleFactorTestValue = text;
        await t.pumpWidget(app(
            QaidaRoundScreen(key: UniqueKey(), stage: stage, seed: seed),
            _MemSettings()));
        await settle(t);
        expect(find.text(prompt), findsOneWidget);
        expect(await outsideCards(t), isEmpty, reason: '$screen ×$text');
      }
    }
  });

  testWidgets('after a weak round the child can try again right away',
      (t) async {
    final s = _MemSettings();
    await t.pumpWidget(
        app(const QaidaRoundScreen(stage: QaidaStage.forms, seed: 3), s));
    await settle(t);
    await play(t, right: 0);
    expect(find.byKey(const Key('qaida_next_stage')), findsNothing);
    await t.tap(find.byKey(const Key('qaida_retry')));
    await settle(t);
    expect(find.text('1/8'), findsOneWidget);
    expect(find.byKey(const Key('qaida_instruction')), findsOneWidget);
    expect(find.byKey(const Key('qaida_score')), findsNothing);
  });
}
