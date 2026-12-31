import 'dart:async';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_font.dart';

class _Settings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

class _Silent implements LessonAudio {
  @override
  Future<void> play(Lesson lesson) async {}
  @override
  Future<void> playAsset(String path) async {}
  @override
  Future<void> stop() async {}
}

/// مصدر السور: كل سورة تصل بعد [after]، وما في [lost] لا يصل.
class _Source implements QuranSource {
  _Source({this.words = 12, this.after = Duration.zero});

  /// كلمات الآية الواحدة. كلام عادي، فلا يُكتب نص قرآني باليد.
  final int words;
  Duration after;
  final lost = <int>{};
  final asked = <int>[];

  @override
  Future<Surah> surah(int n) async {
    asked.add(n);
    if (after > Duration.zero) await Future<void>.delayed(after);
    if (lost.contains(n)) throw const QuranDataException('لا إنترنت');
    return Surah(number: n, name: 'سورة رقم $n', ayahs: [
      for (var i = 1; i <= 7; i++)
        Ayah(
            number: i,
            numberInSurah: i,
            text: List.filled(words, 'كلمة').join(' '),
            audioUrl: 'u$i'),
    ]);
  }
}

/// قصة في كل مشهد منها آية من سورة، إلا الأخير: كلام وحده.
Story _story({int narration = 12, String next = ''}) => Story.fromJson({
      'id': 'x$next',
      'title': 'قصة طويلة الاسم من سطرين على البطاقة$next',
      'bands': ['nashia'],
      'source_type': 'quran',
      'source_note': 'القرآن الكريم (سورة رقم 5، وسورة رقم 6) مع تفسير معروف',
      'lesson': List.filled(12, 'عبرة').join(' '),
      'content_verified': true,
      'scenes': [
        for (final surah in [5, 6, 7])
          {
            'emoji': '🌅',
            'narration': List.filled(narration, 'كلام').join(' '),
            'ayah': {'surah': surah, 'from': 2},
          },
        {'emoji': '⛵', 'narration': 'كلام قصير وحده.'},
      ],
    });

/// القصة على هاتف 360×760 (هاتف 360×800 بعد شريطه) بخط التطبيق نفسه.
Future<ProviderContainer> _open(WidgetTester t, _Source source,
    {Story? story, Size phone = const Size(360, 760)}) async {
  t.view.physicalSize = phone;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final shown = story ?? _story();
  final app = ProviderContainer(overrides: [
    settingsRepositoryProvider.overrideWithValue(_Settings()),
    lessonAudioProvider.overrideWithValue(_Silent()),
    quranSourceProvider.overrideWithValue(source),
    selectedChildProvider.overrideWith((_) async => Child(
        id: 1,
        nickname: 'سلمى',
        avatar: 'star',
        birthYear: DateTime.now().year - 9,
        birthMonth: 1)),
    storyProvider.overrideWith((_, id) async => shown),
    storiesProvider
        .overrideWith((_, band) async => [shown, _story(next: ' التالية')]),
  ]);
  addTearDown(app.dispose);
  await t.pumpWidget(UncontrolledProviderScope(
    container: app,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: StoryScreen(storyId: shown.id)),
    ),
  ));
  return app;
}

Finder _key(String k) => find.byKey(Key(k));

/// إطارات قصيرة: على الصفحة ما لا يهدأ (فانوس يتنفس، وسهم).
Future<void> _wait(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _turn(WidgetTester t) async {
  await t.tap(_key('story_next'));
  await _wait(t, 600);
}

/// كله فوق آخر الصفحة، بلا تمرير.
Matcher _onTheScreen(WidgetTester t) => predicate<Rect>(
    (r) => r.bottom <= t.getRect(_key('story_pages')).bottom,
    'ends above ${t.getRect(_key('story_pages')).bottom}');

void main() {
  setUpAll(loadAppFont);

  testWidgets('the picture makes room for the verse and its button', (t) async {
    await _open(t, _Source(words: 20));
    await _wait(t);
    expect(t.getRect(_key('story_ayah_play')), _onTheScreen(t));
    expect(t.getSize(_key('story_panel_0')).height,
        inInclusiveRange(120, 229)); // أصغر منها بلا آية، وواضحة
    expect(_key('more_below'), findsNothing);

    // ومشهد بلا آية صورته كبيرة كما هي.
    for (var i = 0; i < 3; i++) {
      await _turn(t);
    }
    expect(t.getSize(_key('story_panel_3')).height, 230);
  });

  testWidgets('a verse longer than the screen has an arrow to its end',
      (t) async {
    await _open(t, _Source(words: 60));
    await _wait(t);
    expect(t.getRect(_key('story_ayah_play')), isNot(_onTheScreen(t)));
    for (var i = 0; i < 4 && _key('more_below').evaluate().isNotEmpty; i++) {
      await t.tap(_key('more_below'));
      await _wait(t, 500);
    }
    expect(t.getRect(_key('story_ayah_play')), _onTheScreen(t));
    expect(_key('more_below'), findsNothing);
  });

  testWidgets('a verse that comes late moves nothing above it', (t) async {
    await _open(t, _Source(words: 6, after: const Duration(seconds: 6)));
    await _wait(t, 4500);
    final before = [
      t.getRect(_key('story_panel_0')),
      t.getRect(_key('story_text_0')),
    ];
    expect(_key('story_ayah_play'), findsNothing);
    await _wait(t, 3000);
    expect(t.getRect(_key('story_ayah_play')), _onTheScreen(t));
    expect([
      t.getRect(_key('story_panel_0')),
      t.getRect(_key('story_text_0')),
    ], before);
  });

  testWidgets('the first page waits a little for its verse and comes whole',
      (t) async {
    // المحفوظة على الهاتف لحظة، والتي من الإنترنت ثانية أو اثنتان.
    await _open(t, _Source(after: const Duration(seconds: 2)));
    final heights = <double>{};
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
      final panel = _key('story_panel_0');
      if (panel.evaluate().isEmpty) continue;
      heights.add(t.getSize(panel).height);
      expect(_key('story_ayah_play'), findsOneWidget);
    }
    expect(heights, hasLength(1));
  });

  testWidgets('the verses of all its pages are asked for as it opens',
      (t) async {
    final source = _Source()..lost.add(7);
    await _open(t, source);
    await _wait(t);
    expect(source.asked.toSet(), {5, 6, 7});

    // وما لم يصل منها يُطلب من جديد مع كل صفحة، فيصل قبل صفحته.
    source.lost.clear();
    await _turn(t);
    await _turn(t);
    expect(_key('story_ayah_play'), findsOneWidget);
    expect(source.asked.where((n) => n == 7), hasLength(2));
    expect(source.asked.where((n) => n != 7), [5, 6]);
  });

  testWidgets('the last page shows the next story and its button whole',
      (t) async {
    await _open(t, _Source());
    await _wait(t);
    for (var i = 0; i < 4; i++) {
      await _turn(t);
    }
    await _wait(t);
    expect(t.getSize(_key('story_next_up_title')).height, greaterThan(40),
        reason: 'اسمها في سطرين');
    expect(t.getRect(_key('story_done')), _onTheScreen(t));
    expect(_key('more_below'), findsNothing);
  });

  testWidgets('on a small phone the last page has an arrow to its end',
      (t) async {
    await _open(t, _Source(), phone: const Size(320, 568));
    await _wait(t);
    for (var i = 0; i < 4; i++) {
      await _turn(t);
    }
    await _wait(t);
    expect(t.getRect(_key('story_done')), isNot(_onTheScreen(t)));
    for (var i = 0; i < 4 && _key('more_below').evaluate().isNotEmpty; i++) {
      await t.tap(_key('more_below'));
      await _wait(t, 500);
    }
    expect(t.getRect(_key('story_done')), _onTheScreen(t));
  });
}
