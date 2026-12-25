import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/core/widgets/phone_width.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/listening/listening_player.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/hifz_sky.dart';
import 'package:buraq/domain/listening.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/features/listening/listening_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';
import 'helpers/buttons_tappable.dart';
import 'helpers/ink.dart';

/// مشغّل وهمي: يسجّل ما طلبته الشاشة، ويعرض ما يقوله الاختبار.
class _Player extends ListeningPlayer {
  final asked = <String>[];
  void show(Listening now) => state = now;

  @override
  Listening build() => const Listening();

  @override
  Future<void> play(List<Piece> queue,
      {int at = 0, Duration stopAfter = const Duration(minutes: 30)}) async {
    asked.add('${queue[at].title}، ومعها ${queue.length}، '
        '${stopAfter.inMinutes} دقيقة');
    state = Listening(
        queue: queue,
        at: at,
        step: ListeningStep.playing,
        repeat: state.repeat,
        until: DateTime(2026, 12, 24, 21).add(stopAfter));
  }

  @override
  void pause() {
    asked.add('قف');
    state = state.copyWith(step: ListeningStep.paused);
  }

  @override
  void resume() {
    asked.add('أكمل');
    state = state.copyWith(step: ListeningStep.playing);
  }

  @override
  void next() => asked.add('التالي');

  @override
  void stopAfter(Duration time) {
    if (state.running) asked.add('${time.inMinutes} دقيقة');
  }
}

class _Settings extends SettingsRepository {
  int minutes = 30;
  @override
  Future<int> listeningMinutes() async => minutes;
  @override
  Future<void> setListeningMinutes(int m) async => minutes = m;
}

StoryPiece _story(String id, String title) => StoryPiece(Story(
    id: id,
    title: title,
    icon: '🌙',
    bands: const {AgeBand.atfal},
    sourceType: 'general',
    sourceNote: '-',
    contentVerified: true,
    scenes: const [
      StoryScene(emoji: '🌙', narration: '-'),
      StoryScene(emoji: '🌙', narration: '-'),
      StoryScene(emoji: '🌙', narration: '-'),
    ]));

final _shelf = ListeningShelf(
  surahs: const [
    SurahPiece(1, 'الفاتحة'),
    SurahPiece(114, 'الناس'),
    SurahPiece(113, 'الفلق'),
    SurahPiece(112, 'الإخلاص'),
  ],
  stories: [_story('a', 'قصة أولى'), _story('b', 'قصة ثانية')],
  today: 112,
);

void main() {
  setUpAll(loadAppFont);

  late _Player player;
  late _Settings settings;
  late ProviderContainer app;
  setUp(() {
    player = _Player();
    settings = _Settings();
  });

  Future<void> open(WidgetTester t,
      {int age = 6,
      ListeningShelf? shelf,
      Size size = const Size(392, 850),
      double font = 1}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    final kid = Child(
        id: 1,
        nickname: 'نجمة',
        avatar: 'star',
        birthYear: DateTime.now().year - age,
        birthMonth: 1);
    app = ProviderContainer(overrides: [
      selectedChildProvider.overrideWith((_) async => kid),
      settingsRepositoryProvider.overrideWithValue(settings),
      listeningShelfProvider.overrideWith((_) async => shelf ?? _shelf),
      hifzSkyProvider.overrideWith((_, __) async => const HifzSky([])),
      listeningProvider.overrideWith(() => player),
    ]);
    addTearDown(app.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: app,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (c, page) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(font)),
          child: Directionality(
              textDirection: TextDirection.rtl,
              child: PhoneWidth(child: page!)),
        ),
        home: const ListeningScreen(),
      ),
    ));
    await t.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(Key(k));
  String status(WidgetTester t) => t.widget<Text>(key('listen_status')).data!;
  String title(WidgetTester t) => t.widget<Text>(key('listen_title')).data!;

  Future<void> tap(WidgetTester t, String k) async {
    await t.ensureVisible(key(k));
    await t.pumpAndSettle();
    await t.tap(key(k));
    await t.pumpAndSettle();
  }

  testWidgets('the moon plays the surah of today, pauses it, and goes on',
      (t) async {
    await open(t);
    expect(title(t), 'سورة الإخلاص');
    expect(key('listen_next').hitTestable(), findsNothing);
    await tap(t, 'listen_moon');
    expect(player.asked, ['سورة الإخلاص، ومعها 4، 30 دقيقة']);
    expect(status(t), contains('إطفاء الشاشة'));
    expect(find.text('يتوقف وحده نحو الساعة 9:30'), findsOneWidget);
    await tap(t, 'listen_moon');
    expect(player.asked.last, 'قف');
    expect(status(t), contains('متوقف'));
    await tap(t, 'listen_moon');
    expect(player.asked.last, 'أكمل');
    await tap(t, 'listen_next');
    expect(player.asked.last, 'التالي');
  });

  testWidgets('a surah or a story is chosen by its picture', (t) async {
    await open(t);
    await tap(t, 'listen_114');
    expect(player.asked, ['سورة الناس، ومعها 4، 30 دقيقة']);
    expect(title(t), 'سورة الناس');
    await tap(t, 'listen_b');
    expect(player.asked.last, 'قصة ثانية، ومعها 5، 30 دقيقة');
    // ومن لمس ما يسمعه أوقفه، ولم يُعِده من أوله.
    await tap(t, 'listen_b');
    expect(player.asked.last, 'قف');
    await tap(t, 'listen_b');
    expect(player.asked.last, 'أكمل');
  });

  testWidgets('the time to stop is chosen once, and remembered', (t) async {
    await open(t);
    await tap(t, 'listen_45');
    expect(player.asked, isEmpty);
    await tap(t, 'listen_moon');
    expect(player.asked, ['سورة الإخلاص، ومعها 4، 45 دقيقة']);
    // ومن غيّره أثناء السماع يبدأ العدّ من الآن.
    await tap(t, 'listen_15');
    expect(player.asked.last, '15 دقيقة');
    expect(settings.minutes, 15);
    player = _Player();
    await open(t);
    await tap(t, 'listen_moon');
    expect(player.asked, ['سورة الإخلاص، ومعها 4، 15 دقيقة']);
  });

  testWidgets('the same surah again and again', (t) async {
    await open(t);
    await tap(t, 'listen_repeat');
    expect(app.read(listeningProvider).repeat, isTrue);
    await tap(t, 'listen_repeat');
    expect(app.read(listeningProvider).repeat, isFalse);
  });

  testWidgets('it says what is going on', (t) async {
    await open(t);
    expect(status(t), contains('القمر'));
    final now = Listening(
        queue: _shelf.surahs,
        step: ListeningStep.playing,
        until: DateTime(2026, 12, 24, 21, 5));
    player.show(now.copyWith(waiting: true));
    await t.pump();
    expect(status(t), contains('لحظة'));
    player.show(now.copyWith(step: ListeningStep.failed));
    await t.pumpAndSettle();
    expect(status(t), contains('الإنترنت'));
    player.show(now.copyWith(step: ListeningStep.ended));
    await t.pumpAndSettle();
    expect(status(t), 'انتهى الاستماع.');
    // يبدأ القمر من حيث وقف.
    expect(title(t), 'سورة الفاتحة');
    await tap(t, 'listen_moon');
    expect(player.asked, ['سورة الفاتحة، ومعها 4، 30 دقيقة']);
  });

  testWidgets('at night it says good night', (t) async {
    final day = DayPart.clock;
    addTearDown(() => DayPart.clock = day);
    DayPart.clock = () => DateTime(2026, 12, 24, 21);
    await open(t);
    player.show(const Listening(step: ListeningStep.ended));
    await t.pumpAndSettle();
    expect(status(t), 'انتهى الاستماع. ليلة سعيدة!');
  });

  for (final font in const [1.0, 2.0]) {
    testWidgets('the name of what plays stays on its label, text ×$font',
        (t) async {
      // الهمزة فوق «أ» أعلى ما في أسماء السور.
      const naba = ListeningShelf(surahs: [
        SurahPiece(78, 'النبأ'),
        SurahPiece(80, 'عبس'),
      ], today: 78);
      await open(t, shelf: naba, font: font);
      await t.scrollUntilVisible(find.text('النبأ'), 100,
          scrollable: find.byType(Scrollable).first);
      await t.pump();
      expect(await outsideCards(t), isEmpty);
    });
  }

  testWidgets('teenagers find surahs only, and no empty shelf', (t) async {
    await open(t,
        age: 13, shelf: ListeningShelf(surahs: _shelf.surahs, today: 1));
    expect(find.text('السور'), findsOneWidget);
    expect(find.text('القصص'), findsNothing);
  });

  testWidgets('toddlers see no words, and the names are for the screen reader',
      (t) async {
    final semantics = t.ensureSemantics();
    await open(t,
        age: 3, shelf: ListeningShelf(surahs: _shelf.surahs, today: 1));
    void noWords() {
      for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
        expect(p.text.toPlainText(), isNot(matches(RegExp('[ء-ي0-9]'))));
      }
    }

    noWords();
    expect(t.getSize(key('listen_moon')).width, greaterThan(240));
    expect(find.bySemanticsLabel('تشغيل سورة الفاتحة'), findsOneWidget);
    await tap(t, 'listen_moon');
    noWords();
    expect(find.bySemanticsLabel('إيقاف سورة الفاتحة'), findsOneWidget);
    await expectLater(t, meetsGuideline(buttonsTappableGuideline));
    // بلا إنترنت: علامة، لا كلام.
    player.show(Listening(queue: _shelf.surahs, step: ListeningStep.failed));
    await t.pumpAndSettle();
    noWords();
    expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('الإنترنت')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('listening is not counted from the child\'s time', (t) async {
    await open(t);
    expect(app.read(usagePauseProvider).active, isTrue);
    await t.pumpWidget(const SizedBox());
    expect(app.read(usagePauseProvider).active, isFalse);
  });

  testWidgets('the screen darkens in bed, and the first touch only lights it',
      (t) async {
    await open(t);
    double dark() => t.widget<AnimatedOpacity>(key('listen_dark')).opacity;
    await t.pump(const Duration(minutes: 1));
    expect(dark(), 0, reason: 'لا شيء يُسمع بعد');
    await tap(t, 'listen_moon');
    await t.pump(const Duration(seconds: 9));
    expect(dark(), 0);
    // كل لمسة تؤخره.
    await t.tapAt(const Offset(20, 300));
    await t.pump(const Duration(seconds: 9));
    expect(dark(), 0);
    await t.pump(const Duration(seconds: 4));
    expect(dark(), greaterThan(0.7));
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(key('listen_moon')));
    await t.pumpAndSettle();
    expect(dark(), 0);
    expect(player.asked, hasLength(1), reason: 'أضاءها ولم يوقف الصوت');
    await tap(t, 'listen_moon');
    expect(player.asked.last, 'قف');
    // ولا تُعتم وهو متوقف.
    await t.pump(const Duration(minutes: 1));
    expect(dark(), 0);
  });

  testWidgets('the moon breathes while it plays, and rests in the dark',
      (t) async {
    Breathing.animate = true;
    addTearDown(() => Breathing.animate = false);
    await open(t);
    expect(t.hasRunningAnimations, isFalse);
    await t.tap(key('listen_moon'));
    await t.pump(const Duration(seconds: 5));
    expect(t.hasRunningAnimations, isTrue);
    await t.pump(const Duration(seconds: 12));
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse, reason: 'ترتاح البطارية');
    await t.tap(key('listen_moon'));
    await t.pump();
    expect(t.hasRunningAnimations, isTrue);
    await t.pump(const Duration(seconds: 1));
    await tap(t, 'listen_moon');
    expect(t.hasRunningAnimations, isFalse, reason: 'متوقف');
  });

  for (final size in const [
    Size(320, 480),
    Size(392, 850),
    Size(800, 1280),
    Size(1280, 800),
  ]) {
    testWidgets('it fits toddlers on $size', (t) async {
      await open(t,
          age: 3,
          shelf: ListeningShelf(surahs: _shelf.surahs, today: 1),
          size: size);
      await tap(t, 'listen_moon');
      player.show(player.state.copyWith(step: ListeningStep.failed));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (final k in ['listen_moon', 'listen_repeat']) {
        await t.ensureVisible(key(k));
        await t.pumpAndSettle();
        expect(key(k).hitTestable(), findsOneWidget);
      }
    });
  }

  for (final (name, size, font) in [
    ('a small phone', const Size(320, 568), 1.0),
    ('a small phone with big letters', const Size(320, 568), 1.6),
    ('a usual phone', const Size(392, 850), 1.0),
    ('a tablet', const Size(800, 1280), 1.0),
  ]) {
    testWidgets('it fits $name, and every button is big and has a name',
        (t) async {
      final semantics = t.ensureSemantics();
      await open(t, size: size, font: font);
      expect(t.takeException(), isNull);
      await tap(t, 'listen_moon');
      expect(t.takeException(), isNull);
      for (final k in ['listen_moon', 'listen_next', 'listen_repeat']) {
        await t.ensureVisible(key(k));
        await t.pumpAndSettle();
        expect(key(k).hitTestable(), findsOneWidget);
      }
      // اختيارات الوقت في سطر واحد.
      final line = {
        for (final m in [15, 30, 45]) t.getCenter(key('listen_$m')).dy
      };
      expect(line, hasLength(1));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(buttonsTappableGuideline));
      semantics.dispose();
    });
  }
}
