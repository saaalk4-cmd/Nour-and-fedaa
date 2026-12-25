import 'dart:math';
import 'dart:ui' show BoxHeightStyle;

import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/usage_repository.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/garden_world.dart';
import 'package:buraq/domain/my_goal.dart';
import 'package:buraq/domain/parent_questions.dart';
import 'package:buraq/domain/prayer_log.dart';
import 'package:buraq/domain/story_shelf.dart';
import 'package:buraq/domain/tadabbur.dart';
import 'package:buraq/features/home/home_screen.dart';
import 'package:buraq/features/home/prayer_card.dart';
import 'package:buraq/features/teen/goal_journal_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/every_screen.dart';
import 'helpers/whole_app.dart';

/// كلمة، لا رمز ولا حرف مفرد (ولو مُدّ طرفاه «ـجـ»).
final _word = RegExp(r'[\u0621-\u063A\u0641-\u064A]{2}');

/// هل يقصّ ما حول [p] شيئًا منه: شريط أو بطاقة أو حافة الشاشة؟ (وما في قائمة
/// يصل إليه من يمرّرها.)
bool _clipped(RenderParagraph p) {
  // أطراف السطر فارغة، فلا يضرّ أن يُقصّ منها هذا القدر.
  const spare = 4.0;
  RenderObject child = p;
  while (true) {
    final parent = child.parent;
    final screen = parent is! RenderObject || parent is RenderView;
    final clip = screen
        ? Offset.zero & p.owner!.rootNode!.paintBounds.size
        : parent.describeApproximatePaintClip(child);
    final list = parent is RenderAbstractViewport ? parent : null;
    // ignore: avoid_dynamic_calls
    final Axis? along = list == null ? null : (list as dynamic).axis;
    if (clip != null) {
      final text = MatrixUtils.transformRect(
          p.getTransformTo(screen ? null : parent), Offset.zero & p.size);
      if (along != Axis.horizontal &&
          (text.left < clip.left - spare || text.right > clip.right + spare)) {
        return true;
      }
      if (along != Axis.vertical &&
          (text.top < clip.top - spare || text.bottom > clip.bottom + spare)) {
        return true;
      }
    }
    if (screen || list != null) return false;
    child = parent;
  }
}

/// السطور التي يقع فيها الكلام من [start] إلى [end]: أعلى كل سطر.
Set<int> _lines(RenderParagraph p, int start, int end) => p
    .getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end),
        boxHeightStyle: BoxHeightStyle.max)
    .map((box) => box.top.round())
    .toSet();

/// كلام لا يُقرأ كما هو: قُطع بنقاط، أو مكانه أقصر منه، أو انكسرت فيه كلمة.
Set<String> _spoiled(WidgetTester t) {
  final out = <String>{};
  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    final text = p.text.toPlainText();
    if (p.didExceedMaxLines ||
        p.size.height < p.textSize.height - 1 ||
        p.size.width < p.textSize.width - 1 ||
        // الحروف وحدها تطير على بالوناتها من خارج الشاشة.
        text.contains(_word) && _clipped(p)) {
      out.add('مقطوع: «$text»');
      continue;
    }
    // السطر ينقسم بعد الشرطة («hadith-api») كما ينقسم بعد المسافة.
    for (final word in RegExp(r'[^\s-]+').allMatches(text)) {
      if (_lines(p, word.start, word.end).length > 1) {
        out.add('مكسور: «${word[0]}» في «$text»');
      }
    }
  }
  return out;
}

/// ما يُقرأ لكنه غير مرتّب: كلام زر على سطرين مال إلى جانب، أو صفوف اختيارات
/// تلاصقت.
Iterable<String> _untidy(WidgetTester t) sync* {
  Iterable<RenderObject> under(RenderObject o) sync* {
    final children = <RenderObject>[];
    o.visitChildren(children.add);
    for (final child in children) {
      yield child;
      yield* under(child);
    }
  }

  for (final button in find.bySubtype<ButtonStyleButton>().evaluate()) {
    for (final p in under(button.renderObject!).whereType<RenderParagraph>()) {
      final text = p.text.toPlainText();
      if (p.textAlign != TextAlign.center &&
          _lines(p, 0, text.length).length > 1) {
        yield 'مائل: «$text»';
      }
    }
  }
  final chips = [
    for (final chip in find.byType(RawChip).evaluate())
      t.getRect(find
          .descendant(
              of: find.byWidget(chip.widget), matching: find.byType(Material))
          .first),
  ];
  for (final above in chips) {
    for (final below in chips) {
      final gap = below.top - above.bottom;
      if (gap > -1 && gap < 4 && below.overlaps(above.inflate(4))) {
        yield 'متلاصق: اختيارات';
      }
    }
  }
}

/// حجم كل كلام كما يراه الطفل: بعد تكبير الهاتف، وبعد ما صُغّر ليسعه مكانه.
Map<String, double> _sizes(WidgetTester t) {
  final out = <String, double>{};
  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    final size = p.text.style?.fontSize;
    if (size == null) continue;
    final up = p.getTransformTo(null).getColumn(1);
    out.update(p.text.toPlainText(),
        (old) => min(old, p.textScaler.scale(size) * up.length),
        ifAbsent: () => p.textScaler.scale(size) * up.length);
  }
  return out;
}

/// أقل حجم يُقبل لـ[text] مع أكبر خط، وحجمه المعتاد [usual]: لا يصغر شيء، والكلمة
/// الصغيرة تكبر حتى تصير واضحة. (والرموز والحروف المفردة رسوم في مكانها.)
double _least(String text, double usual) {
  const clear = 22.0;
  if (!text.contains(RegExp(r'[\u0600-\u06FF0-9]'))) return 0;
  return max(usual * 0.95, text.contains(_word) ? min(clear, usual * 1.15) : 0);
}

/// أسماء إخوة ظهرت بأحجام مختلفة، فبدا بعضها أهم من بعض.
Iterable<String> _uneven(Map<String, double> sizes) sync* {
  for (final names in [
    [for (final p in Prayer.values) p.label],
    ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'],
  ]) {
    final shown = {
      for (final n in names)
        if (sizes[n] case final size?) n: size.toStringAsFixed(1),
    };
    if (shown.values.toSet().length > 1) yield 'متفاوت: $shown';
  }
}

/// من اختار أكبر خط في هاتفه (ضعف المعتاد) يقرأ كل كلمة كاملة، ويصل إلى كل زر،
/// ولا يجد كلمة أصغر مما كانت.
void main() {
  useWholeApp();

  const small = Size(360, 640);

  Future<void> check(
      WidgetTester t, int age, List<String> Function(int child) screens,
      {Future<void> Function()? first}) async {
    final lost = <String>{};
    var at = '';
    final report = FlutterError.onError;
    FlutterError.onError = (d) {
      final line = RegExp(r'lib/\S+\.dart:\d+').firstMatch('$d')?[0];
      lost.add('$at: ${d.exceptionAsString().split('\n').first} ($line)');
    };
    // حتى آخر الصفحة، شاشة بعد شاشة.
    Future<void> eachPage(void Function() look) async {
      Iterable<ScrollPosition> lists() => t
          .stateList<ScrollableState>(find.byType(Scrollable))
          .map((s) => s.position)
          .where((p) => p.axis == Axis.vertical && p.hasContentDimensions);
      while (true) {
        look();
        final below = lists().where((p) => p.pixels < p.maxScrollExtent);
        if (below.isEmpty) break;
        final p = below.first;
        p.jumpTo(
            (p.pixels + p.viewportDimension * 0.8).clamp(0, p.maxScrollExtent));
        await t.pump(const Duration(milliseconds: 300));
      }
      for (final p in lists()) {
        p.jumpTo(0);
      }
    }

    Future<void> textScale(double scale) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }

    try {
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openApp(t, age, DateTime(2026, 12, 6, 12),
          shows: find.byType(HomeScreen), screen: small, first: first);
      for (at in screens(child)) {
        final usual = <String, double>{};
        await textScale(1);
        await goTo(t, at);
        await eachPage(() {
          final sizes = _sizes(t);
          usual.addAll(sizes);
          lost.addAll(_spoiled(t)
              .followedBy(_uneven(sizes))
              .followedBy(_untidy(t))
              .map((what) => '$at: بالخط المعتاد: $what'));
        });
        await textScale(2);
        await eachPage(() {
          final sizes = _sizes(t);
          lost.addAll(_spoiled(t)
              .followedBy(_uneven(sizes))
              .followedBy(_untidy(t))
              .map((what) => '$at: $what'));
          for (final MapEntry(key: text, value: size) in sizes.entries) {
            final before = usual[text] ?? 0;
            if (size < _least(text, before)) {
              lost.add('$at: صغير: «$text» '
                  '${size.toStringAsFixed(1)}، وكان ${before.toStringAsFixed(1)}');
            }
          }
        });
      }
      await closeApp(t);
    } finally {
      FlutterError.onError = report;
    }
    expect(lost, isEmpty, reason: lost.join('\n'));
  }

  for (final age in [3, 6, 9, 13]) {
    testWidgets('at age $age every word is whole in the largest text',
        (t) => check(t, age, (_) => screensForAge(age)));
  }

  testWidgets('every word is whole in the largest text on the other screens',
      (t) => check(t, 9, screensForAll));

  /// شهور في التطبيق: دروس [level] وشاراتها، والسور مختومة، وكل يوم له وقته
  /// وصلواته، والحديقة عامرة، وأسئلة وصلها رد.
  Future<void> months(CourseLevel level) async {
    final now = DateTime.now(), today = PrayerClock.now();
    await app.read(childRepositoryProvider).setCourseLevel(child, level);
    final ids = await app.read(lessonRepositoryProvider).idsOf(level.band);
    for (final (i, id) in ids.indexed) {
      await app.read(progressRepositoryProvider).complete(
          childId: child,
          lessonId: id,
          stars: 3,
          mistakes: i % 3,
          now: now.subtract(Duration(days: i ~/ 4 % 150, hours: 1)));
    }
    await app.read(badgeRepositoryProvider).evaluate(child);
    final hifz = app.read(hifzRepositoryProvider);
    final surahs = (await hifz.index()).order;
    await hifz.practiced(child, surahs);
    for (final n in surahs) {
      await hifz.seal(child, n);
    }
    for (var d = 0; d < 7; d++) {
      await UsageRepository()
          .add(child, 900 * (d + 1), now: now.subtract(Duration(days: d)));
    }
    var prayers = const PrayerLog();
    for (final (i, day) in PrayerLog.week(today).indexed) {
      for (final p in Prayer.values.skip(i % 4)) {
        prayers = prayers.toggle(day, p);
      }
    }
    var garden = const GardenWorld();
    for (final item in gardenShop) {
      garden = garden.buy(item, 3000);
    }
    const question = 'لماذا نصوم رمضان؟ وكيف أشرح ذلك لصديقي؟';
    final settings = app.read(settingsRepositoryProvider);
    for (final MapEntry(:key, value: saved) in {
      PrayerLog.key(child): prayers.encode(),
      GardenWorld.key(child): garden.encode(),
      StoryShelf.key(child): StoryShelf([
        for (final s in await app.read(storyRepositoryProvider).all()) s.id
      ]).encode(),
      QuestionBox.key(child): const QuestionBox([])
          .ask(question, now)
          .ask(question, now)
          .ask(question, now)
          .reply(0, 'سؤال جميل! نتكلم عنه الليلة بعد العشاء إن شاء الله.')
          .talkedAbout(1)
          .encode(),
      goalKey(child): MonthlyGoal(
              kind: GoalKind.lessons, target: 20, month: monthKey(today))
          .encode(),
      tadabburKey(child): const TadabburNotebook([])
          .add(TadabburEntry(
              surah: 112,
              surahTitle: 'الإخلاص',
              date: today,
              understood: question,
              act: question))
          .encode(),
    }.entries) {
      await settings.write(key, saved);
    }
  }

  for (final (age, level) in [
    (6, CourseLevel.atfal),
    (9, CourseLevel.nashia2),
    (13, CourseLevel.murahiqun2),
  ]) {
    testWidgets('after months of use at age $age every word is whole too',
        (t) async {
      await check(
          t,
          age,
          (child) => [
                '/home',
                '/achievements',
                '/course',
                '/session/70',
                '/hifz',
                '/garden',
                '/stories',
                '/review',
                if (age > 6) '/prayers',
                if (age > 11) ...['/goal', '/tadabbur', '/ask'],
                '/parent/dashboard',
                '/parent/report/$child',
                '/parent/hifz/$child',
                '/parent/questions/$child',
              ],
          first: () => months(level));
    });
  }
}
