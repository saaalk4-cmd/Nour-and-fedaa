import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/theme/app_theme.dart';
import 'package:buraq/core/widgets/whole_words.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_player.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:buraq/domain/read_along.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/domain/story.dart';
import 'package:buraq/domain/story_shelf.dart';
import 'package:buraq/features/stories/story_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers/app_font.dart';
import 'helpers/ink.dart';

/// عدد آيات السور المستخدمة في القصص، للتحقق من المراجع.
const _ayahCounts = {
  2: 286,
  3: 200,
  7: 206,
  9: 129,
  11: 123,
  12: 111,
  14: 52,
  17: 111,
  19: 98,
  20: 135,
  21: 112,
  22: 78,
  26: 227,
  27: 93,
  28: 88,
  33: 73,
  34: 54,
  37: 182,
  38: 88,
  53: 62,
  59: 24,
  62: 11,
  68: 52,
  74: 56,
  93: 11,
  96: 19,
  105: 5,
  110: 3,
};

/// قصص الأنبياء الأولى (ورقة المراجعة 8)، وما بعدها من ورقة المراجعة 16.
const _anbiyaApproved = ['s_ibrahim', 's_musa_baby', 's_nuh', 's_yunus'];

/// أسماء سور قصص الورقة 16، ليُذكر في مصدر القصة كل سورة أُخذت منها.
const _surahNames = {
  2: 'البقرة',
  3: 'آل عمران',
  7: 'الأعراف',
  11: 'هود',
  12: 'يوسف',
  14: 'إبراهيم',
  19: 'مريم',
  20: 'طه',
  21: 'الأنبياء',
  22: 'الحج',
  26: 'الشعراء',
  27: 'النمل',
  28: 'القصص',
  34: 'سبأ',
  38: 'ص',
  62: 'الجمعة',
};

/// رموز الأشخاص والأيدي والوجوه (وألوان البشرة) ممنوعة في القصص الدينية:
/// الرسم أشياء وطبيعة فقط.
bool _personOrHand(String emoji) => emoji.runes.any((r) =>
    (r >= 0x1F3FB && r <= 0x1F3FF) ||
    (r >= 0x1F3C2 && r <= 0x1F3CC) ||
    (r >= 0x1F440 && r <= 0x1F450) ||
    (r >= 0x1F464 && r <= 0x1F487) ||
    (r >= 0x1F574 && r <= 0x1F57A) ||
    (r >= 0x1F590 && r <= 0x1F596) ||
    (r >= 0x1F600 && r <= 0x1F64F) ||
    (r >= 0x1F6B4 && r <= 0x1F6B6) ||
    (r >= 0x1F910 && r <= 0x1F93E) ||
    (r >= 0x1F970 && r <= 0x1F97A) ||
    (r >= 0x1F9B5 && r <= 0x1F9BF) ||
    (r >= 0x1F9CD && r <= 0x1F9DF) ||
    (r >= 0x1FAC3 && r <= 0x1FAC5) ||
    (r >= 0x1FAE0 && r <= 0x1FAF8) ||
    (r >= 0x270A && r <= 0x270D) ||
    const {0x261D, 0x26F9, 0x1F4AA, 0x1F5E3, 0x1F6A3, 0x1F6C0, 0x1F6CC}
        .contains(r) ||
    const {0x1F90C, 0x1F90F}.contains(r) ||
    // أشياء بوجوه (الشمس والقمر والريح ورجل الثلج والقرع والأقنعة): الوجه على
    // غلاف قصة صحابي يوهم أنه هو. (صنم 🗿 في قصة إبراهيم شيء من القصة.)
    (r >= 0x1F31A && r <= 0x1F31E) ||
    const {0x1F32C, 0x2603, 0x26C4, 0x1F383, 0x1F3AD}.contains(r));

List<Story> _assetStories() => [
      for (final f
          in Directory('assets/content/stories').listSync()
            ..sort((a, b) => a.path.compareTo(b.path)))
        if (f.path.endsWith('.json'))
          Story.fromJsonString(File(f.path).readAsStringSync()),
    ];

/// قصة من الملفات كأنها مسودة لم يوافق عليها المراجع بعد، بلا صوت (كما تكون
/// المسودات)، لاختبار معاينة المراجع بلا اعتماد على مسودة ستُعتمد يومًا.
Story _asDraft(String id) {
  final j =
      jsonDecode(File('assets/content/stories/$id.json').readAsStringSync())
          as Map<String, dynamic>;
  for (final k in ['end_audio', 'end_audio_marks', 'audio_license']) {
    j.remove(k);
  }
  for (final sc in (j['scenes'] as List).cast<Map<String, dynamic>>()) {
    sc.remove('audio');
    sc.remove('audio_marks');
  }
  return Story.fromJson({...j, 'content_verified': false});
}

/// قصص الملفات، وواحدة منها مسودة.
List<Story> _withDraft(String id) => [
      for (final s in _assetStories()) s.id == id ? _asDraft(id) : s,
    ];

Map<String, dynamic> _json({bool verified = false, List<dynamic>? scenes}) => {
      'id': 'x',
      'title': 'قصة',
      'bands': ['atfal'],
      'source_type': 'quran',
      'source_note': 'القرآن الكريم',
      'content_verified': verified,
      'scenes': scenes ??
          [
            {
              'emoji': '🌅',
              'narration': 'أ',
              'ayah': {'surah': 1, 'from': 1}
            },
            {'emoji': '⛵', 'narration': 'ب'},
            {'emoji': '🐋', 'narration': 'ج'},
          ],
    };

/// إعدادات في الذاكرة بدل قاعدة البيانات.
class _MemSettings extends SettingsRepository {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// راوٍ وهمي: يسجّل ما طُلب تشغيله.
class _Audio implements LessonAudio {
  final played = <String>[];
  int stops = 0;

  @override
  Future<void> play(Lesson lesson) async {}

  @override
  Future<void> playAsset(String path) async => played.add(path);

  @override
  Future<void> stop() async => stops++;
}

/// راوٍ يعلن موضع التشغيل، ومقطعه لا ينتهي إلا حين يُنهيه الاختبار.
class _ProgressAudio extends _Audio implements AudioProgress {
  final _pos = StreamController<Duration>.broadcast(sync: true);
  Completer<void>? _clip;

  @override
  Stream<Duration> get position => _pos.stream;

  void at(int ms) => _pos.add(Duration(milliseconds: ms));
  void finish() => _clip?.complete();

  @override
  Future<void> playAsset(String path) {
    played.add(path);
    return (_clip = Completer<void>()).future;
  }
}

/// الكلمة الملوّنة الآن في نص الصفحة، أو null.
String? _lit(WidgetTester t, String key) {
  final text = t.widget<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)));
  for (final c in (text.textSpan as TextSpan?)?.children ?? const []) {
    if (c is TextSpan && c.style?.backgroundColor != null) return c.text;
  }
  return null;
}

/// قارئ وهمي: يسجّل الآيات المطلوب تلاوتها.
class _Quran implements QuranPlayer {
  final played = <List<String>>[];
  int stops = 0;

  /// تلاوة طويلة: يصل صوتها مع [sound]، ثم تبقى حتى تُوقَف.
  Completer<void>? sound;
  Completer<void> _halt = Completer();

  @override
  Future<void> playAll(List<String> urls,
      {int repeatEach = 1, void Function(int index)? onAyah}) async {
    played.add(urls);
    if (sound == null) return;
    final halt = _halt = Completer();
    await Future.any([sound!.future, halt.future]);
    if (halt.isCompleted) return;
    onAyah?.call(0);
    await halt.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (!_halt.isCompleted) _halt.complete();
  }
}

Child _kid(int age) => Child(
    id: 1,
    nickname: 'سلمى',
    avatar: 'star',
    birthYear: DateTime.now().year - age,
    birthMonth: 1);

Widget _reader(String id,
        {required _Audio audio,
        _Quran? quran,
        Child? child,
        Surah? surah,
        _MemSettings? settings,
        ThemeData? theme,
        Story? story}) =>
    ProviderScope(
      overrides: [
        settingsRepositoryProvider
            .overrideWithValue(settings ?? _MemSettings()),
        lessonAudioProvider.overrideWithValue(audio),
        if (quran != null) quranPlayerProvider.overrideWithValue(quran),
        selectedChildProvider.overrideWith((_) async => child),
        if (surah != null) surahProvider.overrideWith((_, __) async => surah),
        storyProvider.overrideWith((_, id) async =>
            story ?? _assetStories().firstWhere((s) => s.id == id)),
        storiesProvider.overrideWith((_, band) async =>
            _assetStories().where((s) => s.visibleFor(band)).toList()),
      ],
      child: MaterialApp(
        theme: theme,
        home: Directionality(
            textDirection: TextDirection.rtl, child: StoryScreen(storyId: id)),
      ),
    );

/// تحميل الأصول حقيقي؛ ننتظر بإطارات ثابتة بدل pumpAndSettle.
Future<void> _settle(WidgetTester t) async {
  await t
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  for (var i = 0; i < 25; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('prophet stories are valid, sourced and approved by the reviewer', () {
    final stories = [
      for (final s in _assetStories())
        if (_anbiyaApproved.contains(s.id)) s,
    ];
    expect(stories.map((s) => s.id), _anbiyaApproved);
    for (final s in stories) {
      expect(s.sourceType, 'quran', reason: s.id);
      // وافق عليها المراجع الشرعي (ورقة المراجعة 8، 9 ديسمبر 2026).
      expect(s.contentVerified, isTrue, reason: s.id);
      expect(s.sourceNote, contains('ورقة المراجعة 8'), reason: s.id);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia}, reason: s.id);
      for (final sc in s.scenes) {
        // قرار المراجع: السرد كلام غير مباشر، فلا يُقرأ كأنه لفظ الآية اللي تحته.
        expect(sc.narration ?? '', isNot(contains(':')), reason: s.id);
        final a = sc.ayah;
        if (a == null) continue;
        expect(a.to, lessThanOrEqualTo(_ayahCounts[a.surah]!),
            reason: '${s.id}: ${a.surah}:${a.to}');
      }
    }
  });

  test('the later prophet stories are approved, with a basis for each scene',
      () {
    final stories = [
      for (final s in _assetStories())
        if (s.sourceType == 'quran' && !_anbiyaApproved.contains(s.id)) s,
    ];
    expect(stories.map((s) => s.id), [
      's_adam',
      's_ayyub',
      's_dawud',
      's_isa',
      's_kaaba',
      's_musa_sea',
      's_salih',
      's_sulayman_1_naml',
      's_sulayman_2_hudhud',
      's_yusuf_1_bir',
      's_yusuf_2_misr',
      's_zakariya',
    ]);
    // أساس كل مشهد لورقة المراجعة 16: آياته، أو آيات أخرى بالمرجع تُطبع في الورقة.
    final notes =
        jsonDecode(File('content/drafts/stories/notes.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final s in stories) {
      // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 16، 30 ديسمبر 2026):
      // تصل للأطفال والناشئة وحدهم.
      expect(s.contentVerified, isTrue, reason: s.id);
      expect(s.sourceNote, contains('ورقة المراجعة 16'), reason: s.id);
      expect(s.sourceNote, isNot(contains('مسودة')), reason: s.id);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia}, reason: s.id);
      for (final band in AgeBand.values) {
        expect(s.visibleFor(band), s.bands.contains(band),
            reason: '${s.id}: ${band.name}');
      }
      expect(s.lesson, isNotEmpty, reason: s.id);
      // المرجع داخل السورة، والسورة مذكورة في مصدر القصة.
      void check(AyahRef a) {
        expect(a.to, lessThanOrEqualTo(_ayahCounts[a.surah]!),
            reason: '${s.id}: ${a.surah}:${a.to}');
        expect(s.sourceNote, contains('سورة ${_surahNames[a.surah]} '),
            reason: '${s.id}: ${a.surah}');
      }

      final basis = notes[s.id] as Map<String, dynamic>;
      for (final (i, sc) in s.scenes.indexed) {
        // قرار المراجع: السرد كلام غير مباشر، فلا يُقرأ كأنه لفظ الآية اللي تحته.
        expect(sc.narration ?? '', isNot(contains(':')), reason: s.id);
        expect(sc.narration, isNotEmpty, reason: s.id);
        if (sc.ayah case final a?) {
          check(a);
        } else {
          expect(basis['${i + 1}'], isNotNull,
              reason: '${s.id} مشهد ${i + 1}: بلا آيات ولا أساس');
        }
      }
      for (final MapEntry(:key, :value) in basis.entries) {
        expect(int.parse(key), inInclusiveRange(1, s.scenes.length),
            reason: '${s.id}: ملاحظة لمشهد غير موجود');
        final note = value as Map<String, dynamic>;
        expect(note['note'], isNotEmpty, reason: '${s.id} مشهد $key');
        for (final a in note['ayahs'] as List? ?? const []) {
          check(AyahRef.fromJson(a as Map<String, dynamic>));
        }
      }
    }
  });

  test('prophet stories are shelved in their well-known order', () {
    final all = _assetStories();
    final anbiya = StoryCollection.anbiya.storiesOf(all).map((s) => s.id);
    // كل قصة نبي في الترتيب مرة واحدة، ولا اسم في الترتيب بلا قصة.
    expect(anbiya, anbiyaOrder);
    expect(anbiyaOrder.toSet(), hasLength(anbiyaOrder.length));
    // قصة بلا مكان في الترتيب تأتي آخر القسم ولا تختفي.
    final extra = Story.fromJson({..._json(), 'id': 'a_new'});
    expect(StoryCollection.anbiya.storiesOf([extra, ...all]).last.id, 'a_new');
    // الرف كله: الأقسام بترتيبها، وكل قصة مرة واحدة.
    final shelf = StoryCollection.onShelf(all);
    expect(shelf, hasLength(all.length));
    expect(shelf.map((s) => s.id).toSet(), hasLength(all.length));
    expect(shelf.map((s) => s.collection.index).toList(),
        [...shelf.map((s) => s.collection.index)]..sort());
    expect(shelf.first.id, 's_adam');
  });

  test('Seerah stories are valid, sourced and approved by the reviewer', () {
    final stories = [
      for (final s in _assetStories())
        if (s.id.startsWith('s_seerah_')) s,
    ];
    expect(stories.map((s) => s.id), [
      's_seerah_1_fil',
      's_seerah_2_yatim',
      's_seerah_3_iqra',
      's_seerah_4_isra',
      's_seerah_5_hijra',
      's_seerah_6_fath',
      's_seerah_7_khuluq',
    ]);
    // أساس كل مشهد بلا آيات (وما احتاج قرار المراجع) من ورقة المراجعة 9.
    final notes =
        jsonDecode(File('content/drafts/stories/notes.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final s in stories) {
      // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 9، 16 ديسمبر 2026).
      expect(s.contentVerified, isTrue, reason: s.id);
      expect(s.sourceNote, contains('ورقة المراجعة 9'), reason: s.id);
      expect(s.sourceNote, isNot(contains('مسودة')), reason: s.id);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia}, reason: s.id);
      expect(s.scenes.any((sc) => sc.ayah != null), isTrue, reason: s.id);
      final basis = notes[s.id] as Map<String, dynamic>? ?? const {};
      for (final (i, sc) in s.scenes.indexed) {
        expect(sc.narration ?? '', isNot(contains(':')), reason: s.id);
        final a = sc.ayah;
        if (a == null) {
          expect(basis['${i + 1}'], isNotNull,
              reason: '${s.id} مشهد ${i + 1}: بلا آيات ولا أساس');
        } else {
          expect(a.to, lessThanOrEqualTo(_ayahCounts[a.surah]!),
              reason: '${s.id}: ${a.surah}:${a.to}');
        }
      }
      for (final n in basis.values.cast<Map<String, dynamic>>()) {
        if (n['hadith'] case final String id) {
          expect(File('assets/content/hadith/$id.json').existsSync(), isTrue,
              reason: id);
        }
      }
    }
  });

  test('companions stories are sourced and approved by the reviewer', () {
    final stories = [
      for (final s in _assetStories())
        if (s.id.startsWith('s_sahaba_')) s,
    ];
    expect(stories.map((s) => s.id), [
      's_sahaba_1_anas',
      's_sahaba_2_ibn_abbas',
      's_sahaba_3_nakhla',
      's_sahaba_4_daif',
      's_sahaba_5_bilal',
      's_sahaba_6_huraira',
      's_sahaba_7_abu_bakr',
      's_sahaba_8_fatima',
    ]);
    // أساس كل مشهد لورقة المراجعة 11: حديث محفوظ في التطبيق، أو علامة لقرار المراجع.
    final notes =
        jsonDecode(File('content/drafts/stories/notes.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final s in stories) {
      // وافق عليها المراجع الشرعي كما هي (ورقة المراجعة 11، 18 ديسمبر 2026):
      // تصل للأطفال والناشئة وحدهم.
      expect(s.contentVerified, isTrue, reason: s.id);
      expect(s.sourceType, 'seerah', reason: s.id);
      expect(s.sourceNote, contains('ورقة المراجعة 11'), reason: s.id);
      expect(s.sourceNote, isNot(contains('مسودة')), reason: s.id);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia}, reason: s.id);
      for (final band in AgeBand.values) {
        expect(s.visibleFor(band), s.bands.contains(band),
            reason: '${s.id}: ${band.name}');
      }
      final basis = notes[s.id] as Map<String, dynamic>;
      for (final (i, sc) in s.scenes.indexed) {
        // قرار المراجع في ورقة 9: السرد كلام غير مباشر.
        expect(sc.narration ?? '', isNot(contains(':')), reason: s.id);
        expect(basis['${i + 1}'], isNotNull,
            reason: '${s.id} مشهد ${i + 1}: بلا أساس');
        if (sc.ayah case final a?) {
          expect(a.to, lessThanOrEqualTo(_ayahCounts[a.surah]!),
              reason: '${s.id}: ${a.surah}:${a.to}');
        }
      }
      expect(basis.keys, hasLength(s.scenes.length), reason: s.id);
      for (final n in basis.values.cast<Map<String, dynamic>>()) {
        if (n['hadith'] case final String id) {
          final h = jsonDecode(
                  File('assets/content/hadith/$id.json').readAsStringSync())
              as Map<String, dynamic>;
          // البخاري ومسلم فقط، بنص محفوظ في التطبيق.
          expect({'صحيح البخاري', 'صحيح مسلم'}, contains(h['collection']),
              reason: id);
          expect(h['text_source'], contains('قصص الصحابة'), reason: id);
        }
      }
    }
  });

  test('religious stories are drawn with things and nature, never people', () {
    expect(_personOrHand('🤲'), isTrue);
    expect(_personOrHand('👦'), isTrue);
    expect(_personOrHand('👋🏽'), isTrue);
    expect(_personOrHand('🌞'), isTrue);
    expect(_personOrHand('🌝'), isTrue);
    expect(_personOrHand('🕋'), isFalse);
    expect(_personOrHand('☀️'), isFalse);
    expect(_personOrHand('🌙'), isFalse);
    for (final s in _assetStories()) {
      expect({'quran', 'seerah', 'educational'}, contains(s.sourceType),
          reason: s.id);
      if (s.sourceType == 'educational') continue;
      for (final e in [s.icon, for (final sc in s.scenes) sc.emoji]) {
        expect(_personOrHand(e), isFalse, reason: '${s.id}: $e');
      }
    }
  });

  test('illustrated tales: drawn scenes, no people, no religious text', () {
    final tales = [
      for (final s in _assetStories())
        if (s.sourceType == 'educational') s,
    ];
    expect(tales.map((s) => s.id),
        ['s_dove_ant', 's_elephant_spring', 's_tortoise_rabbit']);
    // نص لا يحتاج المراجع الشرعي: بلا آيات ولا أحاديث ولا كلام ديني.
    const religious = [
      'الله',
      'النبي',
      'رسول',
      'ﷺ',
      'القرآن',
      'حديث',
      'سورة',
      'آية',
      'عليه السلام',
      'رضي',
    ];
    for (final s in tales) {
      expect(s.sourceType, 'educational');
      expect(s.contentVerified, isTrue);
      expect(s.bands, {AgeBand.atfal, AgeBand.nashia});
      expect(s.scenes, hasLength(4));
      final words = [
        s.title,
        s.lesson!,
        for (final sc in s.scenes) sc.narration!,
      ].join(' ');
      for (final w in religious) {
        expect(words, isNot(contains(w)), reason: '${s.id}: $w');
      }
      for (final sc in s.scenes) {
        expect(sc.ayah, isNull);
        expect(File(sc.image!).existsSync(), isTrue, reason: sc.image);
      }
    }
  });

  test('drafts never reach children; verified stories reach their bands', () {
    final draft = Story.fromJson(_json());
    final ok = Story.fromJson(_json(verified: true));
    expect(draft.visibleFor(AgeBand.atfal), isFalse);
    expect(ok.visibleFor(AgeBand.atfal), isTrue);
    expect(ok.visibleFor(AgeBand.murahiqun), isFalse);
  });

  test('a story needs scenes, a source, and verses when it is from the Quran',
      () {
    expect(
        () => Story.fromJson(_json(scenes: [
              {'emoji': '🌅', 'narration': 'أ'},
            ])),
        throwsFormatException);
    expect(
        () => Story.fromJson(_json(scenes: [
              for (var i = 0; i < 3; i++) {'emoji': '🌅', 'narration': 'أ'},
            ])),
        throwsFormatException);
    expect(() => AyahRef.fromJson({'surah': 115, 'from': 1}),
        throwsFormatException);
  });

  test('every story sits in its shelf section', () {
    for (final s in _assetStories()) {
      // الصحابة بحقل collection في ملفاتها، والباقي من نوع المصدر.
      final expected = s.id.startsWith('s_sahaba_')
          ? StoryCollection.sahaba
          : switch (s.sourceType) {
              'quran' => StoryCollection.anbiya,
              'seerah' => StoryCollection.seerah,
              _ => StoryCollection.tales,
            };
      expect(s.collection, expected, reason: s.id);
    }
    expect(Story.fromJson(_json()).collection, StoryCollection.anbiya);
    expect(Story.fromJson({..._json(), 'collection': 'tales'}).collection,
        StoryCollection.tales);
    expect(() => Story.fromJson({..._json(), 'collection': 'sahabah'}),
        throwsFormatException);
    // رموز الأقسام أشياء وطبيعة، كرموز القصص.
    for (final c in StoryCollection.values) {
      expect(_personOrHand(c.icon), isFalse, reason: c.name);
    }
  });

  testWidgets('children see every approved story for their band', (t) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final kids = c.listen(storiesProvider(AgeBand.atfal), (_, __) {});
    final teens = c.listen(storiesProvider(AgeBand.murahiqun), (_, __) {});
    final all = c.listen(allStoriesProvider, (_, __) {});
    await t.runAsync(() async {
      await c.read(storiesProvider(AgeBand.atfal).future);
      await c.read(storiesProvider(AgeBand.murahiqun).future);
      await c.read(allStoriesProvider.future);
    });
    const seerah = [
      's_seerah_1_fil',
      's_seerah_2_yatim',
      's_seerah_3_iqra',
      's_seerah_4_isra',
      's_seerah_5_hijra',
      's_seerah_6_fath',
      's_seerah_7_khuluq',
    ];
    expect(kids.read().value!.map((s) => s.id), [
      's_adam',
      's_ayyub',
      's_dawud',
      's_dove_ant',
      's_elephant_spring',
      's_ibrahim',
      's_isa',
      's_kaaba',
      's_musa_baby',
      's_musa_sea',
      's_nuh',
      // قصص الصحابة الثماني (ورقة المراجعة 11).
      for (final n in [
        '1_anas',
        '2_ibn_abbas',
        '3_nakhla',
        '4_daif',
        '5_bilal',
        '6_huraira',
        '7_abu_bakr',
        '8_fatima'
      ])
        's_sahaba_$n',
      's_salih',
      // قصص السيرة السبع، بعد موافقة المراجع (ورقة المراجعة 9).
      ...seerah,
      's_sulayman_1_naml',
      's_sulayman_2_hudhud',
      's_tortoise_rabbit',
      's_yunus',
      's_yusuf_1_bir',
      's_yusuf_2_misr',
      's_zakariya',
    ]);
    expect(teens.read().value, isEmpty);
    // لا مسودة تنتظر المراجع.
    expect(all.read().value!.length, 34);
    expect(all.read().value!.where((s) => !s.contentVerified), isEmpty);
  });

  testWidgets('a drawn tale shows its pictures and ends with its lesson',
      (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        storyProvider.overrideWith(
            (_, id) async => _assetStories().firstWhere((s) => s.id == id)),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoryScreen(storyId: 's_dove_ant')),
      ),
    ));
    await _settle(t);
    expect(find.byKey(const Key('story_draft_banner')), findsNothing);
    final img = t.widget<Image>(find.byKey(const Key('story_image_0')));
    expect((img.image as AssetImage).assetName,
        'assets/brand/stories/s_dove_ant_1.webp');
    expect(find.textContaining('نملة صغيرة'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_lesson')), findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('story_counter'))).data, '5 من 5');
  });

  testWidgets('the shelf and the list show the drawn covers', (t) async {
    final kid = Child(
        id: 1,
        nickname: 'سلمى',
        avatar: 'star',
        birthYear: DateTime.now().year - 7,
        birthMonth: 1);
    // القصص من الملفات مباشرة: صور الاختبار اللي قبله بتشغل قراءة الأصول.
    final overrides = [
      selectedChildProvider.overrideWith((_) async => kid),
      storiesProvider.overrideWith((_, band) async => [
            for (final s in _assetStories())
              if (s.visibleFor(band)) s,
          ]),
    ];
    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Column(children: [StoriesShelf()]))),
      ),
    ));
    await _settle(t);
    expect(find.text('قصص مصوّرة (34)'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('stories_fan')),
            matching: find.byType(Image)),
        findsNWidgets(3));

    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: StoriesScreen()),
      ),
    ));
    await _settle(t);
    expect(find.text('قصص مصوّرة'), findsOneWidget);
    // القائمة أطول من الشاشة: ننزل قسمًا قسمًا وقصة قصة بالترتيب، فلو جاء
    // قسم أو قصة قبل مكانها لا يجدها النزول. القصص المرسومة غلافها أول مشهد،
    // وقصص الأنبياء والسيرة والصحابة بلا رسوم فغلافها أيقونة.
    const drawn = {'s_dove_ant', 's_elephant_spring', 's_tortoise_rabbit'};
    final sections = {
      // بترتيب القصص المشهور لا بترتيب الملفات.
      StoryCollection.anbiya: [
        's_adam',
        's_nuh',
        's_salih',
        's_ibrahim',
        's_kaaba',
        's_yusuf_1_bir',
        's_yusuf_2_misr',
        's_ayyub',
        's_musa_baby',
        's_musa_sea',
        's_dawud',
        's_sulayman_1_naml',
        's_sulayman_2_hudhud',
        's_yunus',
        's_zakariya',
        's_isa',
      ],
      // قصص السيرة السبع، ثم قصص الصحابة الثماني في قسمها.
      StoryCollection.seerah: [
        for (final n in [
          '1_fil',
          '2_yatim',
          '3_iqra',
          '4_isra',
          '5_hijra',
          '6_fath',
          '7_khuluq'
        ])
          's_seerah_$n',
      ],
      StoryCollection.sahaba: [
        for (final n in [
          '1_anas',
          '2_ibn_abbas',
          '3_nakhla',
          '4_daif',
          '5_bilal',
          '6_huraira',
          '7_abu_bakr',
          '8_fatima'
        ])
          's_sahaba_$n',
      ],
      StoryCollection.tales: [
        's_dove_ant',
        's_elephant_spring',
        's_tortoise_rabbit'
      ],
    };
    for (final MapEntry(key: section, value: ids) in sections.entries) {
      final header = find.byKey(Key('story_group_${section.name}'));
      await t.scrollUntilVisible(header, 120);
      expect(find.descendant(of: header, matching: find.text(section.label)),
          findsOneWidget);
      expect(
          t
              .widget<Text>(
                  find.byKey(Key('story_group_count_${section.name}')))
              .data,
          '${ids.length}');
      for (final id in ids) {
        final tile = find.byKey(Key('story_$id'));
        await t.scrollUntilVisible(tile, 120);
        expect(tile, findsOneWidget);
        expect(find.byKey(Key('story_cover_$id')),
            drawn.contains(id) ? findsOneWidget : findsNothing);
        // كلها معتمدة: مفيش شارة «مسودة» على أي قصة في قائمة الأطفال.
        expect(find.descendant(of: tile, matching: find.text('مسودة')),
            findsNothing);
      }
    }
  });

  testWidgets('the reviewer previews a draft story, marked as a draft',
      (t) async {
    Surah fake(int n, int count) => Surah(number: n, name: 'سورة $n', ayahs: [
          for (var i = 1; i <= count; i++)
            Ayah(number: i, numberInSurah: i, text: 'آية $n:$i', audioUrl: ''),
        ]);
    // نعاين قصة الهجرة كأنها مسودة جديدة.
    final stories = _withDraft('s_seerah_5_hijra');
    final overrides = [
      allStoriesProvider.overrideWith((_) async => stories),
      surahProvider.overrideWith((_, n) async => fake(n, _ayahCounts[n]!)),
      storyProvider
          .overrideWith((_, id) async => stories.firstWhere((s) => s.id == id)),
    ];
    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoriesScreen(drafts: true)),
      ),
    ));
    await _settle(t);
    final tile = find.byKey(const Key('story_s_seerah_5_hijra'));
    await t.scrollUntilVisible(tile, 120, maxScrolls: 100);
    expect(find.descendant(of: tile, matching: find.text('مسودة')),
        findsOneWidget);
    // «قصص الصحابة» في قسمها بعد السيرة، معتمدة بلا شارة «مسودة».
    final sahaba = find.byKey(const Key('story_group_sahaba'));
    await t.scrollUntilVisible(sahaba, 120);
    expect(
        t.widget<Text>(find.byKey(const Key('story_group_count_sahaba'))).data,
        '8');
    final fatima = find.byKey(const Key('story_s_sahaba_8_fatima'));
    await t.scrollUntilVisible(fatima, 120);
    expect(find.descendant(of: fatima, matching: find.text('مسودة')),
        findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('story_group_tales')), 120);

    await t.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoryScreen(storyId: 's_seerah_5_hijra')),
      ),
    ));
    await _settle(t);
    expect(find.byKey(const Key('story_draft_banner')), findsOneWidget);
    // المشهد الثالث: آية التوبة 40 من المصدر بالمرجع.
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.textContaining('آية 9:40'), findsOneWidget);
  });

  testWidgets('the reader turns pages and ends with the lesson', (t) async {
    final fake = Surah(number: 37, name: 'الصافات', ayahs: [
      for (var i = 1; i <= 182; i++)
        Ayah(number: i, numberInSurah: i, text: 'آية $i', audioUrl: ''),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        surahProvider.overrideWith((_, __) async => fake),
        storyProvider.overrideWith(
            (_, id) async => _assetStories().firstWhere((s) => s.id == id)),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: StoryScreen(storyId: 's_yunus')),
      ),
    ));
    await _settle(t);
    expect(find.byKey(const Key('story_draft_banner')), findsNothing);
    expect(find.textContaining('آية 139'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_lesson')), findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('story_counter'))).data, '8 من 8');
  });

  test('a narrated story needs a voice license', () {
    final narrated = _json(verified: true, scenes: [
      {
        'emoji': '🌅',
        'narration': 'أ',
        'audio': 'assets/audio/stories/x_1.mp3'
      },
      {
        'emoji': '⛵',
        'narration': 'ب',
        'ayah': {'surah': 1, 'from': 1}
      },
      {'emoji': '🐋', 'narration': 'ج'},
    ]);
    expect(() => Story.fromJson(narrated), throwsFormatException);
    final ok = Story.fromJson({...narrated, 'audio_license': 'ElevenLabs'});
    expect(ok.narrated, isTrue);
    expect(Story.fromJson(_json(verified: true)).narrated, isFalse);
    expect(
        () => Story.fromJson(
            {..._json(verified: true), 'end_audio': 'assets/audio/x.mp3'}),
        throwsFormatException);
  });

  test('every approved story has a narrator for each page and its lesson', () {
    final approved = [
      for (final s in _assetStories())
        if (s.contentVerified) s,
    ];
    expect(approved, hasLength(34));
    // قصص معتمدة تنتظر رصيد ElevenLabs الجديد (12 يناير 2027)
    // لصوت راويها، وتُقرأ حتى ذلك الحين بلا راوٍ. تُحذف من هنا حين يُربط صوتها.
    const waitingForVoice = {
      's_seerah_3_iqra',
      's_seerah_4_isra',
      's_seerah_5_hijra',
      's_seerah_6_fath',
      's_seerah_7_khuluq',
      's_sahaba_1_anas',
      's_sahaba_2_ibn_abbas',
      's_sahaba_3_nakhla',
      's_sahaba_4_daif',
      's_sahaba_5_bilal',
      's_sahaba_6_huraira',
      's_sahaba_7_abu_bakr',
      's_sahaba_8_fatima',
      's_adam',
      's_salih',
      's_kaaba',
      's_yusuf_1_bir',
      's_yusuf_2_misr',
      's_ayyub',
      's_musa_sea',
      's_dawud',
      's_sulayman_1_naml',
      's_sulayman_2_hudhud',
      's_zakariya',
      's_isa',
    };
    for (final s in approved) {
      if (waitingForVoice.contains(s.id)) {
        expect(s.narrated, isFalse, reason: s.id);
        continue;
      }
      expect(s.narrated, isTrue, reason: s.id);
      expect(s.audioLicense, contains('ElevenLabs'), reason: s.id);
      for (final (i, sc) in s.scenes.indexed) {
        expect(sc.audio, 'assets/audio/stories/${s.id}_${i + 1}.mp3',
            reason: s.id);
        expect(File(sc.audio!).existsSync(), isTrue, reason: sc.audio);
        // توقيت لكل كلمة (يتحقق fromJson أن عددها عدد كلمات السرد).
        expect(sc.audioMarks, isNotNull, reason: sc.audio);
      }
      expect(s.endAudio, 'assets/audio/stories/${s.id}_end.mp3');
      expect(s.endAudioMarks, isNotNull, reason: s.endAudio);
      expect(File(s.endAudio!).existsSync(), isTrue, reason: s.endAudio);
    }
    // المسودات بلا صوت: صوتها بعد موافقة المراجع.
    for (final s in _assetStories()) {
      if (!s.contentVerified) expect(s.narrated, isFalse, reason: s.id);
    }
  });

  test('the next story is the first unread one after it on the shelf', () {
    final onShelf = [
      for (final id in ['a', 'b', 'c'])
        Story.fromJson({..._json(verified: true), 'id': id}),
    ];
    String? after(String id, [List<String> done = const []]) =>
        StoryShelf(done).nextAfter(id, onShelf)?.id;
    expect(after('a'), 'b');
    expect(after('a', ['b']), 'c');
    // بعد آخر الرف نرجع لأول قصة لم يقرأها.
    expect(after('c', ['c']), 'a');
    expect(after('c', ['a', 'c']), 'b');
    // قرأها كلها: لا اقتراح (والقصة نفسها ليست اقتراحًا).
    expect(after('b', ['a', 'c']), isNull);
    expect(after('b', ['a', 'b', 'c']), isNull);
    // قصة ليست على رفّ الطفل (فئة أخرى): أول ما لم يقرأ.
    expect(after('x', ['a']), 'b');
    expect(const StoryShelf().nextAfter('a', const []), isNull);
  });

  testWidgets('the end page offers the next unread story', (t) async {
    final settings = _MemSettings();
    final stories = [
      for (final s in _assetStories())
        if (s.visibleFor(AgeBand.nashia)) s,
    ];
    // كما في التطبيق: الرف، ثم القصة فوقه.
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Text('الرف')),
      GoRoute(
          path: '/story/:id',
          builder: (_, state) => Directionality(
              textDirection: TextDirection.rtl,
              child: StoryScreen(storyId: state.pathParameters['id']!))),
    ]);
    addTearDown(router.dispose);
    // قرأ قصة صالح عليه السلام من قبل، فالتالية بعد نوح هي إبراهيم عليهما السلام.
    settings.data[StoryShelf.key(1)] = const StoryShelf(['s_salih']).encode();
    await t.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        lessonAudioProvider.overrideWithValue(_Audio()),
        quranPlayerProvider.overrideWithValue(_Quran()),
        selectedChildProvider.overrideWith((_) async => _kid(9)),
        surahProvider.overrideWith(
            (_, n) async => Surah(number: n, name: 'سورة $n', ayahs: const [])),
        storiesProvider.overrideWith((_, __) async => stories),
        storyProvider.overrideWith(
            (_, id) async => _assetStories().firstWhere((s) => s.id == id)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await _settle(t);
    router.push('/story/s_nuh');
    await _settle(t);
    final card = find.byKey(const Key('story_next_up'));
    expect(card, findsNothing);
    for (var i = 0; i < 6; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.text('انتهت القصة'), findsOneWidget);
    expect(
        t.widget<WholeWords>(find.byKey(const Key('story_next_up_title'))).text,
        'إبراهيم عليه السلام والنار');
    expect(StoryShelf.decode(settings.data[StoryShelf.key(1)]).done,
        ['s_salih', 's_nuh']);
    await t.ensureVisible(card);
    await _settle(t);
    await t.tap(card);
    await _settle(t);
    // فُتحت القصة التالية من أولها مكان القديمة.
    expect(find.widgetWithText(AppBar, 'إبراهيم عليه السلام والنار'),
        findsOneWidget);
    expect(
        t.widget<Text>(find.byKey(const Key('story_counter'))).data, '1 من 7');
    // والرجوع منها للرف مباشرة، لا للقصة التي انتهت.
    router.pop();
    await _settle(t);
    expect(find.text('الرف'), findsOneWidget);
    expect(find.byType(StoryScreen), findsNothing);
  });

  testWidgets('no next story for a draft or when every story is read',
      (t) async {
    Future<void> end(String id,
        {required List<String> read, bool draft = false}) async {
      final settings = _MemSettings();
      settings.data[StoryShelf.key(1)] = StoryShelf(read).encode();
      final story =
          draft ? _asDraft(id) : _assetStories().firstWhere((s) => s.id == id);
      await t.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          lessonAudioProvider.overrideWithValue(_Audio()),
          quranPlayerProvider.overrideWithValue(_Quran()),
          selectedChildProvider.overrideWith((_) async => _kid(9)),
          storiesProvider.overrideWith((_, __) async => [
                for (final s in _assetStories())
                  if (s.visibleFor(AgeBand.nashia)) s,
              ]),
          storyProvider.overrideWith((_, __) async => story),
        ],
        child: MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: StoryScreen(storyId: id)),
        ),
      ));
      await _settle(t);
      for (var i = 0; i < story.scenes.length; i++) {
        await t.tap(find.byKey(const Key('story_next')));
        await _settle(t);
      }
      expect(find.text('انتهت القصة'), findsOneWidget);
    }

    final all = [for (final s in _assetStories()) s.id];
    await end('s_dove_ant', read: const []);
    expect(find.byKey(const Key('story_next_up')), findsOneWidget);
    await end('s_dove_ant', read: all);
    expect(find.byKey(const Key('story_next_up')), findsNothing);
    await end('s_dove_ant', read: const [], draft: true);
    expect(find.byKey(const Key('story_next_up')), findsNothing);
  });

  test('the story shelf keeps finished stories, newest last', () {
    var shelf = const StoryShelf();
    expect(shelf.has('a'), isFalse);
    shelf = shelf.add('a').add('b').add('a');
    expect(shelf.done, ['b', 'a']);
    expect(shelf.has('a'), isTrue);
    expect(StoryShelf.decode(shelf.encode()).done, ['b', 'a']);
    expect(StoryShelf.decode(null).done, isEmpty);
    expect(StoryShelf.decode('ليس json').done, isEmpty);
    expect(StoryShelf.decode('{"v":1,"done":["a",3,"","a"]}').done, ['a']);
    expect(StoryShelf.key(4), 'stories_4');
  });

  testWidgets('finishing a story puts a check on its cover', (t) async {
    final settings = _MemSettings();
    await t.pumpWidget(_reader('s_dove_ant',
        audio: _Audio(), child: _kid(9), settings: settings));
    await _settle(t);
    // نصف القصة لا يكفي.
    await t.tap(find.byKey(const Key('story_next')));
    await _settle(t);
    expect(settings.data, isEmpty);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_end')), findsOneWidget);
    expect(
        find.text('حكاية قديمة يرويها الناس للأطفال، بتصرّف.'), findsOneWidget);
    expect(StoryShelf.decode(settings.data['stories_1']).done, ['s_dove_ant']);

    // في القائمة: علامة ✓ على غلافها وحدها.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        selectedChildProvider.overrideWith((_) async => _kid(9)),
        storiesProvider.overrideWith((_, band) async => [
              for (final s in _assetStories())
                if (s.visibleFor(band)) s,
            ]),
      ],
      child: const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: StoriesScreen()),
      ),
    ));
    await _settle(t);
    // الحكايات آخر الأقسام: ننزل إليها.
    await t.scrollUntilVisible(
        find.byKey(const Key('story_s_elephant_spring')), 300);
    expect(find.byKey(const Key('story_read_s_dove_ant')), findsOneWidget);
    expect(find.byKey(const Key('story_read_s_elephant_spring')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('قرأتها')), findsOneWidget);
  });

  test('the end page names the source, without our review papers', () {
    final source = {for (final s in _assetStories()) s.id: s.source};
    expect(source['s_nuh'], 'القرآن الكريم (سورة هود 37–44).');
    expect(source['s_seerah_1_fil'],
        'القرآن الكريم (سورة الفيل 1–5) مع التفسير الميسّر. ومشهد المولد في عام الفيل من السيرة النبوية لابن هشام.');
    expect(source['s_sahaba_1_anas'],
        'صحيح البخاري (2768 و6038) بالمعنى، ونصّاهما محفوظان في التطبيق.');
    expect(source['s_elephant_spring'], 'حكاية من تأليف براق.');
    for (final MapEntry(:key, :value) in source.entries) {
      expect(value, isNotEmpty, reason: key);
      expect(value, isNot(contains('المراجع')), reason: key);
    }
  });

  testWidgets('the reviewer previewing a draft adds nothing to the shelf',
      (t) async {
    final settings = _MemSettings();
    await t.pumpWidget(_reader('s_seerah_5_hijra',
        audio: _Audio(),
        child: _kid(9),
        settings: settings,
        story: _asDraft('s_seerah_5_hijra'),
        surah: Surah(number: 9, name: 'التوبة', ayahs: [
          for (var i = 1; i <= 129; i++)
            Ayah(number: i, numberInSurah: i, text: 'آية $i', audioUrl: ''),
        ])));
    await _settle(t);
    final pages = _assetStories()
        .firstWhere((s) => s.id == 's_seerah_5_hijra')
        .scenes
        .length;
    for (var i = 0; i < pages; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    expect(find.byKey(const Key('story_end')), findsOneWidget);
    expect(settings.data, isEmpty);
  });

  test('word timings follow the text, word by word', () {
    expect(readAlongWords(' ذهبت نملة  صغيرة '), ['ذهبت', 'نملة', 'صغيرة']);
    expect(wordAt(const [100, 500, 900], 50), -1);
    expect(wordAt(const [100, 500, 900], 100), 0);
    expect(wordAt(const [100, 500, 900], 899), 1);
    expect(wordAt(const [100, 500, 900], 5000), 2);

    Map<String, dynamic> scene(List<int> marks, {String? audio = 'a.mp3'}) => {
          'emoji': '🐜',
          'narration': 'ذهبت نملة صغيرة',
          if (audio != null) 'audio': audio,
          'audio_marks': marks,
        };
    expect(StoryScene.fromJson(scene([0, 400, 900])).audioMarks, [0, 400, 900]);
    // عدد مختلف، أو ترتيب مقلوب، أو توقيت بلا صوت: يُرفض.
    expect(() => StoryScene.fromJson(scene([0, 400])), throwsFormatException);
    expect(
        () => StoryScene.fromJson(scene([0, 900, 400])), throwsFormatException);
    expect(() => StoryScene.fromJson(scene([0, 400, 900], audio: null)),
        throwsFormatException);

    final end = {
      ..._json(verified: true),
      'lesson': 'الخير يعود إلينا',
      'end_audio': 'e.mp3',
      'audio_license': 'ElevenLabs',
    };
    expect(
        Story.fromJson({
          ...end,
          'end_audio_marks': [0, 300, 700]
        }).endAudioMarks,
        [0, 300, 700]);
    expect(
        () => Story.fromJson({
              ...end,
              'end_audio_marks': [0, 300]
            }),
        throwsFormatException);
  });

  testWidgets('the word the narrator says lights up in the text', (t) async {
    final audio = _ProgressAudio();
    await t.pumpWidget(_reader('s_dove_ant', audio: audio, child: _kid(6)));
    await _settle(t);
    expect(audio.played, ['assets/audio/stories/s_dove_ant_1.mp3']);
    expect(_lit(t, 'story_text_0'), isNull);
    // «ذهبت نملة صغيرة إلى النهر لتشرب، …» كلمة بكلمة مع الصوت.
    audio.at(0);
    await t.pump();
    expect(_lit(t, 'story_text_0'), 'ذهبت');
    audio.at(1100);
    await t.pump();
    expect(_lit(t, 'story_text_0'), 'صغيرة');
    audio.at(7000);
    await t.pump();
    expect(_lit(t, 'story_text_0'), 'الماء.');
    // انتهى المقطع: لا كلمة ملوّنة.
    audio.finish();
    await t.pump();
    await t.pump();
    expect(_lit(t, 'story_text_0'), isNull);

    // الصفحة التالية تتلوّن من أولها، وإطفاء «اقرأ لي» يطفئ التلوين.
    await t.tap(find.byKey(const Key('story_next')));
    await _settle(t);
    audio.at(0);
    await t.pump();
    expect(_lit(t, 'story_text_1'), isNotNull);
    await t.tap(find.byKey(const Key('story_read_aloud')));
    await t.pump();
    expect(_lit(t, 'story_text_1'), isNull);
    audio.at(2000);
    await t.pump();
    expect(_lit(t, 'story_text_1'), isNull);

    // العبرة: تتلوّن كلماتها بعد «انتهت القصة».
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    await t.ensureVisible(find.byKey(const Key('story_lesson_speak')));
    await t.tap(find.byKey(const Key('story_lesson_speak')));
    await t.pump();
    audio.at(1000);
    await t.pump();
    expect(_lit(t, 'story_lesson'), isNull);
    audio.at(2400);
    await t.pump();
    expect(_lit(t, 'story_lesson'), 'الخير');
  });

  testWidgets('the narrator reads each page to a six-year-old', (t) async {
    final audio = _Audio();
    await t.pumpWidget(_reader('s_dove_ant', audio: audio, child: _kid(6)));
    await _settle(t);
    expect(audio.played, ['assets/audio/stories/s_dove_ant_1.mp3']);
    expect(
        t.getSemantics(find.byKey(const Key('story_read_aloud'))),
        matchesSemantics(
            label: 'اقرأ لي',
            isButton: true,
            hasToggledState: true,
            isToggled: true,
            hasTapAction: true));
    await t.tap(find.byKey(const Key('story_next')));
    await _settle(t);
    expect(audio.played.last, 'assets/audio/stories/s_dove_ant_2.mp3');

    // يطفئ «اقرأ لي»: الصفحات تمر صامتة، والسماعة على الرسمة تعيد الصوت.
    await t.tap(find.byKey(const Key('story_read_aloud')));
    await _settle(t);
    await t.tap(find.byKey(const Key('story_next')));
    await _settle(t);
    expect(audio.played, hasLength(2));
    await t.ensureVisible(find.byKey(const Key('story_speak_2')));
    await t.tap(find.byKey(const Key('story_speak_2')));
    await _settle(t);
    expect(audio.played.last, 'assets/audio/stories/s_dove_ant_3.mp3');

    // صفحة النهاية: العبرة بصوت الراوي.
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byKey(const Key('story_next')));
      await _settle(t);
    }
    await t.ensureVisible(find.byKey(const Key('story_lesson_speak')));
    await t.tap(find.byKey(const Key('story_lesson_speak')));
    await _settle(t);
    expect(audio.played.last, 'assets/audio/stories/s_dove_ant_end.mp3');

    // الخروج يسكت الراوي.
    final stops = audio.stops;
    await t.pumpWidget(const SizedBox());
    expect(audio.stops, greaterThan(stops));
  });

  testWidgets('a nine-year-old reads alone, and can ask for the narrator',
      (t) async {
    final audio = _Audio();
    await t
        .pumpWidget(_reader('s_elephant_spring', audio: audio, child: _kid(9)));
    await _settle(t);
    expect(audio.played, isEmpty);
    await t.ensureVisible(find.byKey(const Key('story_speak_0')));
    await t.tap(find.byKey(const Key('story_speak_0')));
    await _settle(t);
    expect(audio.played, ['assets/audio/stories/s_elephant_spring_1.mp3']);
    await t.tap(find.byKey(const Key('story_read_aloud')));
    await _settle(t);
    expect(audio.played.last, 'assets/audio/stories/s_elephant_spring_1.mp3');
    expect(audio.played, hasLength(2));
    await t.tap(find.byKey(const Key('story_next')));
    await _settle(t);
    expect(audio.played.last, 'assets/audio/stories/s_elephant_spring_2.mp3');
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the lowest mark of a verse stays off its reference, ×$scale',
        (t) async {
      await loadAppFont();
      t.view.physicalSize = const Size(360, 2400);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      const verse = 'جملة عادية نسيمٌۭ';
      await t.pumpWidget(_reader('s_yunus',
          audio: _Audio(),
          quran: _Quran(),
          child: _kid(9),
          theme: AppTheme.light(),
          surah: Surah(number: 37, name: 'الصافات', ayahs: [
            for (var i = 1; i <= 182; i++)
              Ayah(number: i, numberInSurah: i, text: verse, audioUrl: 'u$i'),
          ])));
      await _settle(t);
      final mark = await inkOnScreen(t, find.textContaining(verse));
      final reference = await inkOnScreen(t, find.textContaining('الصافات'));
      expect(mark.bottom, lessThan(reference.top));
    });
  }

  testWidgets('a prophet story recites its verse with the reciter', (t) async {
    t.view.physicalSize = const Size(824, 1830); // هاتف 412×915
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final fake = Surah(number: 37, name: 'الصافات', ayahs: [
      for (var i = 1; i <= 182; i++)
        Ayah(number: i, numberInSurah: i, text: 'آية $i', audioUrl: 'u$i'),
    ]);
    final audio = _Audio(), quran = _Quran();
    await t.pumpWidget(_reader('s_yunus',
        audio: audio, quran: quran, child: _kid(6), surah: fake));
    await _settle(t);
    expect(audio.played, ['assets/audio/stories/s_yunus_1.mp3']);
    // لوحة المشهد بلا رسمة تملأ عرض الصفحة (412 ناقص الحشو 20 من كل جانب).
    expect(t.getSize(find.byKey(const Key('story_panel_0'))).width, 372);
    final stops = audio.stops;
    await t.ensureVisible(find.byKey(const Key('story_ayah_play')));
    await t.tap(find.byKey(const Key('story_ayah_play')));
    await _settle(t);
    // الراوي يسكت، ثم تُتلى آية المشهد.
    expect(audio.stops, greaterThan(stops));
    expect(quran.played, [
      ['u139']
    ]);

    // إنترنت بطيء: علامة أن الصوت قادم، ثم لمسة ثانية توقف التلاوة.
    final ring = find.byKey(const Key('sound_ring'));
    quran.sound = Completer();
    await t.tap(find.byKey(const Key('story_ayah_play')));
    await _settle(t);
    expect(find.text('أوقف التلاوة'), findsOneWidget);
    expect(ring, findsOneWidget);
    quran.sound!.complete();
    await t.pump();
    await t.pump();
    expect(ring, findsNothing);
    var qStops = quran.stops;
    await t.tap(find.byKey(const Key('story_ayah_play')));
    await t.pump();
    expect(quran.stops, qStops + 1);
    expect(find.text('استمع للآية'), findsOneWidget);
    expect(quran.played, hasLength(2));

    // الصفحة التالية تسكت القارئ.
    await t.tap(find.byKey(const Key('story_ayah_play')));
    await _settle(t);
    qStops = quran.stops;
    await t.tap(find.byKey(const Key('story_next')));
    await _settle(t);
    expect(quran.stops, greaterThan(qStops));
    expect(audio.played.last, 'assets/audio/stories/s_yunus_2.mp3');
  });
}
