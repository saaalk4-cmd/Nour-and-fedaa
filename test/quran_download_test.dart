import 'dart:convert';
import 'dart:io';

import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/ayah_audio_cache.dart';
import 'package:buraq/data/quran/quran_download.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/quran/sqlite_quran_cache.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/features/parent/quran_download_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/full_disk.dart';

/// خادم وهمي للنص والتلاوة: كلام تجريبي بعدد آيات كل سورة، وكل تلاوة 3 بايت.
class _Server {
  final texts = <int>[];
  final sounds = <String>[];

  /// ينقطع الإنترنت بعد هذا العدد من التلاوات.
  int? soundsLeft;
  bool offline = false;

  /// يُستدعى مع كل تلاوة تُطلب.
  void Function()? onSound;

  static String url(int surah, int ayah) =>
      'https://cdn.example/$surah/$ayah.mp3';

  static List<Map<String, dynamic>> editions(int n) {
    final count = kKnownAyahCounts[n]!;
    Map<String, dynamic> edition(
            String format, String id, Map<String, dynamic> Function(int) of) =>
        {
          'number': n,
          'name': 'سورة $n',
          'numberOfAyahs': count,
          'edition': {'format': format, 'identifier': id},
          'ayahs': [
            for (var i = 1; i <= count; i++)
              {'number': n * 1000 + i, 'numberInSurah': i, ...of(i)}
          ],
        };
    return [
      edition('text', 'quran-uthmani', (i) => {'text': 'كلام تجريبي $i'}),
      edition('audio', kQuranReciter, (i) => {'audio': url(n, i)}),
    ];
  }

  http.Client get client => MockClient((req) async {
        if (offline) throw const SocketException('offline');
        if (req.url.host == 'api.alquran.cloud') {
          final n = int.parse(req.url.pathSegments[2]);
          texts.add(n);
          return http.Response.bytes(
              utf8.encode(jsonEncode({'code': 200, 'data': editions(n)})), 200);
        }
        if (soundsLeft == 0) throw const SocketException('offline');
        soundsLeft = soundsLeft == null ? null : soundsLeft! - 1;
        sounds.add('${req.url}');
        onSound?.call();
        return http.Response.bytes([1, 2, 3], 200,
            headers: {'content-type': 'audio/mpeg'});
      });
}

Child _kid(int age, {int id = 1}) => Child(
    id: id,
    nickname: 'نجمة',
    avatar: 'star',
    birthYear: DateTime.now().year - age,
    birthMonth: 1);

const _all = 38;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late _Server server;
  late Directory phone;
  setUp(() async {
    server = _Server();
    phone = Directory.systemTemp.createTempSync('buraq_download');
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(phone.path);
  });

  /// التطبيق على هذا الهاتف: كل استدعاء كأنه فتح جديد له.
  ProviderContainer open({List<Child> kids = const []}) {
    final box = ProviderContainer(overrides: [
      quranSourceProvider.overrideWithValue(CachingQuranSource(
          remote: AlQuranCloudSource(client: server.client),
          cache: SqliteQuranCache())),
      ayahAudioCacheProvider.overrideWithValue(
          AyahAudioCache(baseDir: () async => phone, client: server.client)),
      childrenProvider.overrideWith((_) async => kids),
      selectedChildProvider.overrideWith((_) async => kids.firstOrNull),
    ]);
    addTearDown(box.dispose);
    return box;
  }

  group('downloading the family surahs', () {
    test('all of them once, and then nothing is asked of the internet',
        () async {
      final box = open(kids: [_kid(9)]);
      final download = box.read(quranDownloadProvider.notifier);
      QuranDownloadState now() => box.read(quranDownloadProvider);

      await download.count();
      expect(now().surahs, hasLength(_all));
      expect(now().surahs.first, 1);
      expect(now().saved, isEmpty);
      expect(now().megabytesLeft, 29);
      expect(server.texts, isEmpty, reason: 'العدّ وحده لا يستهلك الإنترنت');
      expect(server.sounds, isEmpty);

      final seen = <String?>[];
      box.listen(quranDownloadProvider, (_, s) => seen.add(s.now));
      await download.start();
      expect(now().complete, isTrue);
      expect((now().running, now().failed, now().megabytesLeft),
          (false, false, 0));
      expect(seen.first, isNotNull);
      expect(seen.last, isNull);
      expect(seen.toSet(), hasLength(_all + 1));

      final ayahs = kKnownAyahCounts.values.fold(0, (a, b) => a + b);
      // البسملة هي آية الفاتحة الأولى نفسها، فلا تُنزَّل مرتين.
      expect(server.sounds, hasLength(ayahs));
      expect(server.sounds.toSet(), hasLength(ayahs));
      expect(server.texts.toSet(), hasLength(_all));

      // فتح التطبيق من جديد بلا إنترنت: كل شيء على الهاتف.
      server.offline = true;
      final later = open(kids: [_kid(9)]);
      await later.read(quranDownloadProvider.notifier).count();
      expect(later.read(quranDownloadProvider).complete, isTrue);
    });

    test('a lost connection says so, and the next time goes on from there',
        () async {
      final box = open(kids: [_kid(9)]);
      final download = box.read(quranDownloadProvider.notifier);
      server.soundsLeft = 60;
      await download.start();
      final stopped = box.read(quranDownloadProvider);
      expect((stopped.failed, stopped.running), (true, false));
      expect(stopped.saved, isNotEmpty);
      expect(stopped.saved.length, lessThan(_all));

      server.soundsLeft = null;
      await download.start();
      expect(box.read(quranDownloadProvider).complete, isTrue);
      expect(box.read(quranDownloadProvider).failed, isFalse);
      expect(server.sounds.toSet().length, server.sounds.length,
          reason: 'ما نُزِّل لا يُنزَّل ثانية');
    });

    test('a phone that fills up is not told as a lost connection', () async {
      addTearDown(() => IOOverrides.global = null);
      final box = open(kids: [_kid(9)]);
      final download = box.read(quranDownloadProvider.notifier);
      server.onSound = () {
        if (server.sounds.length == 60) IOOverrides.global = FullDisk();
      };
      await download.start();
      final stopped = box.read(quranDownloadProvider);
      expect(
          (stopped.failed, stopped.full, stopped.running), (true, true, false));
      expect(stopped.saved, isNotEmpty);

      IOOverrides.global = null;
      server.onSound = null;
      await download.start();
      final now = box.read(quranDownloadProvider);
      expect((now.complete, now.failed, now.full), (true, false, false));
    });

    test('the parent can stop it, and what came down stays', () async {
      final box = open(kids: [_kid(9)]);
      final download = box.read(quranDownloadProvider.notifier);
      server.onSound = () {
        if (server.sounds.length == 60) download.stop();
      };
      await download.start();
      final s = box.read(quranDownloadProvider);
      expect((s.running, s.failed), (false, false));
      expect(s.saved, isNotEmpty);
      // ما كان في الطريق يصل، ولا يُطلب بعده شيء.
      expect(server.sounds.length, lessThan(65));
      final saved = s.saved.length;
      await download.count();
      expect(box.read(quranDownloadProvider).saved, hasLength(saved));
    });

    test('two taps start one download', () async {
      final box = open(kids: [_kid(9)]);
      final download = box.read(quranDownloadProvider.notifier);
      await Future.wait([download.start(), download.start()]);
      expect(box.read(quranDownloadProvider).complete, isTrue);
      expect(server.sounds.toSet().length, server.sounds.length);
    });

    test('a toddler family gets the surahs of its lessons only', () async {
      final box = open(kids: [_kid(3), _kid(4, id: 2)]);
      await box.read(quranDownloadProvider.notifier).count();
      expect(box.read(quranDownloadProvider).surahs,
          [1, 114, 113, 112, 110, 108, 103]);
      expect(box.read(quranDownloadProvider).megabytesLeft, 2);
      // ومعهم أخ أكبر: سور الحفظ كلها.
      final mixed = open(kids: [_kid(3), _kid(6, id: 2)]);
      await mixed.read(quranDownloadProvider.notifier).count();
      expect(mixed.read(quranDownloadProvider).surahs, hasLength(_all));
    });
  });

  group('the texts of the memorization surahs', () {
    Future<Child> add(int age) async {
      final id = await ChildRepository().add(ChildDraft(
          nickname: 'نجمة',
          avatar: 'star',
          birthYear: DateTime.now().year - age,
          birthMonth: 1));
      return _kid(age, id: id);
    }

    test('are kept once, so that any lantern opens without internet', () async {
      final kid = await add(9);
      await open(kids: [kid]).read(offlinePrefetchProvider.future);
      expect(server.texts.toSet(), hasLength(_all));
      expect(server.texts, hasLength(_all), reason: 'كل سورة مرة واحدة');
      // التلاوة لسور الحصة فقط: الباقي يطلبه الأهل أو يُحفظ مع السماع.
      expect(server.sounds.length, lessThan(120));

      server.texts.clear();
      await open(kids: [kid]).read(offlinePrefetchProvider.future);
      expect(server.texts, isEmpty);
      server.offline = true;
      final s = await open(kids: [kid]).read(quranSourceProvider).surah(78);
      expect(s.ayahs, hasLength(40));
    });

    test('wait for the next time when there is no internet', () async {
      final kid = await add(9);
      server.offline = true;
      expect(await open(kids: [kid]).read(offlinePrefetchProvider.future), 0);
      server.offline = false;
      await open(kids: [kid]).read(offlinePrefetchProvider.future);
      expect(server.texts.toSet(), hasLength(_all));
    });

    test('are not needed by a toddler', () async {
      final kid = await add(3);
      await open(kids: [kid]).read(offlinePrefetchProvider.future);
      expect(server.texts.toSet().length, lessThan(6));
    });
  });

  group('the parents tile', () {
    late _FakeDownload fake;

    Future<void> show(WidgetTester t, QuranDownloadState s) async {
      fake = _FakeDownload(s);
      await t.pumpWidget(ProviderScope(
        overrides: [quranDownloadProvider.overrideWith(() => fake)],
        child: const MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: QuranDownloadTile())),
        ),
      ));
      await t.pump();
    }

    String words(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('offline_quran_words'))).data!;

    final surahs = [for (final n in kKnownAyahCounts.keys) n];

    testWidgets('counts first, then says what downloading takes', (t) async {
      await show(t, const QuranDownloadState());
      expect(fake.log, ['count']);
      expect(words(t), 'لتعمل سور الحفظ بلا إنترنت.');
      fake.put(QuranDownloadState(surahs: surahs));
      await t.pump();
      expect(words(t), contains('على الواي فاي (نحو 29 ميجابايت)'));
      await t.tap(find.byKey(const Key('offline_quran_tile')));
      expect(fake.log, ['count', 'start']);
    });

    testWidgets('shows the surah coming down, and can stop', (t) async {
      await show(
          t,
          QuranDownloadState(
              surahs: surahs, saved: const {1, 114}, now: 'الفلق'));
      expect(
          words(t), 'يُحمَّل الآن: سورة الفلق. محفوظ على الهاتف 2 من 38 سورة.');
      final bar =
          t.widget<GlossyBar>(find.byKey(const Key('offline_quran_bar')));
      expect(bar.value, closeTo(2 / 38, 0.001));
      // لمس السطر نفسه لا يبدأ تحميلًا ثانيًا.
      await t.tap(find.byKey(const Key('offline_quran_words')));
      expect(fake.log, ['count']);
      await t.tap(find.byKey(const Key('offline_quran_stop')));
      expect(fake.log, ['count', 'stop']);
    });

    testWidgets('says why it stopped, and when all is saved', (t) async {
      await show(t,
          QuranDownloadState(surahs: surahs, saved: const {1}, failed: true));
      expect(
          words(t),
          'توقف التحميل، تأكد من الاتصال بالإنترنت. '
          'محفوظ على الهاتف 1 من 38 سورة. المس هنا لتكمل.');
      expect(find.byKey(const Key('offline_quran_bar')), findsNothing);
      fake.put(QuranDownloadState(
          surahs: surahs, saved: const {1}, failed: true, full: true));
      await t.pump();
      expect(
          words(t),
          'توقف التحميل، فذاكرة الهاتف ممتلئة. أفرغ قليلًا منها. '
          'محفوظ على الهاتف 1 من 38 سورة. المس هنا لتكمل.');
      fake.put(QuranDownloadState(surahs: surahs, saved: surahs.toSet()));
      await t.pump();
      expect(words(t), 'سور الحفظ كلها على الهاتف، وتعمل بلا إنترنت.');
      await t.tap(find.byKey(const Key('offline_quran_tile')));
      expect(fake.log, ['count'], reason: 'لا شيء بقي ليُحمَّل');
    });
  });
}

/// تحميل وهمي: حاله من الاختبار، ويسجّل ما طُلب منه.
class _FakeDownload extends QuranDownload {
  _FakeDownload(this._first);
  final QuranDownloadState _first;
  final log = <String>[];

  void put(QuranDownloadState s) => state = s;

  @override
  QuranDownloadState build() => _first;
  @override
  Future<void> count() async => log.add('count');
  @override
  Future<void> start() async => log.add('start');
  @override
  void stop() => log.add('stop');
}
