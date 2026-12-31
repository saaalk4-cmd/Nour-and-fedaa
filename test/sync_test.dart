import 'dart:async';
import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/repositories/badge_repository.dart';
import 'package:buraq/data/repositories/child_repository.dart';
import 'package:buraq/data/repositories/hifz_repository.dart';
import 'package:buraq/data/repositories/placement_repository.dart';
import 'package:buraq/data/repositories/progress_repository.dart';
import 'package:buraq/data/repositories/review_repository.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/data/sync/cloud_store.dart';
import 'package:buraq/data/sync/sync_service.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/course_level.dart';
import 'package:buraq/domain/level_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// جهاز جديد = قاعدة محلية فارغة جديدة.
Future<void> _freshDevice() async {
  await AppDatabase.instance.close();
  await databaseFactory
      .setDatabasesPath(Directory.systemTemp.createTempSync('buraq_test').path);
}

Future<int> _addChild(String name) => ChildRepository().add(
    ChildDraft(nickname: name, avatar: 'star', birthYear: 2019, birthMonth: 3));

/// هاتف من هواتف الأسرة، وعليه قاعدة بياناته.
class _Phone {
  final _dir = Directory.systemTemp.createTempSync('buraq_test').path;

  /// يُفتح التطبيق على هذا الهاتف، وما بعده يجري عليه.
  Future<SyncService> open(CloudStore cloud) async {
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(_dir);
    return SyncService(uid: 'u1', store: cloud);
  }
}

/// سحابة يُعرف كم مرة كُتب فيها، وقد يتأخر جوابها عن الإعدادات.
class _Cloud extends MemoryCloudStore {
  var writes = 0;

  /// سُئلت عن الإعدادات، ثم تجيب بما كان فيها حين سُئلت.
  Completer<void>? asked, answer;

  @override
  Future<void> saveChild(
      String uid, String cloudId, Map<String, dynamic> data) {
    writes++;
    return super.saveChild(uid, cloudId, data);
  }

  @override
  Future<void> saveSettings(String uid, Map<String, dynamic> data) {
    writes++;
    return super.saveSettings(uid, data);
  }

  @override
  Future<Map<String, dynamic>?> loadSettings(String uid) async {
    final now = await super.loadSettings(uid);
    final then = now == null ? null : Map.of(now);
    asked?.complete();
    await answer?.future;
    return then;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(_freshDevice);

  test('every new child gets a stable cloud id', () async {
    final a = await ChildRepository().byId(await _addChild('أ'));
    final b = await ChildRepository().byId(await _addChild('ب'));
    expect(a!.cloudId, hasLength(32));
    expect(a.cloudId, isNot(b!.cloudId));
  });

  test(
      'a family moves to a new device with progress, levels, badges, reviews and settings',
      () async {
    final store = MemoryCloudStore();
    final id = await _addChild('نجمة');
    await ProgressRepository().complete(childId: id, lessonId: 'l1', stars: 3);
    await PlacementRepository().save(
        id,
        const Placement(
            band: AgeBand.atfal,
            levels: {'quran': 2, 'arabic': 3},
            surahs: {112}));
    await BadgeRepository().evaluate(id);
    await HifzRepository().seal(id, 112, on: DateTime(2026, 12, 20));
    await SettingsRepository().setDailyLimitMinutes(45);
    await SettingsRepository().setSectionEnabled('arabic', false);
    final cloudId = (await ChildRepository().byId(id))!.cloudId;

    await SyncService(uid: 'u1', store: store).pushAll();
    expect(store.children['u1']!.keys, [cloudId]);

    await _freshDevice();
    expect(await ChildRepository().all(), isEmpty);
    expect(await SyncService(uid: 'u1', store: store).pull(), isTrue);

    final restored = (await ChildRepository().all()).single;
    expect(restored.nickname, 'نجمة');
    expect(restored.cloudId, cloudId);
    expect(restored.stars, 3);
    expect(await ProgressRepository().isDone(restored.id, 'l1'), isTrue);
    final placement = await PlacementRepository().of(restored.id);
    expect(placement.band, AgeBand.atfal);
    expect(placement.levels, {'quran': 2, 'arabic': 3});
    expect(placement.surahs, {112});
    expect(await BadgeRepository().earned(restored.id), ['first_lesson']);
    // أختام الحفظ التي وضعها ولي الأمر تنتقل بتواريخها.
    expect(await HifzRepository().seals(restored.id),
        {112: DateTime(2026, 12, 20)});
    expect(
        await ReviewRepository().due(restored.id, now: DateTime(2100)), ['l1']);
    expect(await SettingsRepository().dailyLimitMinutes(), 45);
    expect(await SettingsRepository().isSectionEnabled('arabic'), isFalse);
  });

  test('pulling twice does not duplicate children', () async {
    final store = MemoryCloudStore();
    await _addChild('أ');
    final sync = SyncService(uid: 'u1', store: store);
    await sync.pushAll();
    await sync.pull();
    await sync.pull();
    expect((await ChildRepository().all()).length, 1);
  });

  test('merge keeps local work and adds up the stars', () async {
    final store = MemoryCloudStore();
    final id = await _addChild('أ');
    final sync = SyncService(uid: 'u1', store: store);
    await ProgressRepository()
        .complete(childId: id, lessonId: 'cloud', stars: 5);
    await sync.pushChild(id); // السحابة: 5 نجوم ودرس cloud

    // محليًا بعد ذلك على جهاز آخر لنفس الطفل: درس آخر بنجمتين فقط
    final cloudDoc = store.children['u1']!.values.single;
    await _freshDevice();
    final localId = await ChildRepository().add(const ChildDraft(
        nickname: 'أ', avatar: 'star', birthYear: 2019, birthMonth: 3));
    final db = await AppDatabase.instance.database;
    await db.update('children', {'cloud_id': cloudDoc['cloud_id']},
        where: 'id = ?', whereArgs: [localId]);
    await ProgressRepository()
        .complete(childId: localId, lessonId: 'local', stars: 2);

    await sync.pull();
    final c = (await ChildRepository().all()).single;
    expect(c.stars, 7); // نجوم الدرسين
    expect(await ProgressRepository().isDone(c.id, 'local'), isTrue);
    expect(await ProgressRepository().isDone(c.id, 'cloud'), isTrue);
  });

  test('deleting a child removes its cloud copy', () async {
    final store = MemoryCloudStore();
    final id = await _addChild('أ');
    final sync = SyncService(uid: 'u1', store: store);
    await sync.pushChild(id);
    final cloudId = (await ChildRepository().byId(id))!.cloudId!;
    await sync.deleteChild(cloudId);
    expect(store.children['u1'], isEmpty);
  });

  test('each parent only sees their own data in the store', () async {
    final store = MemoryCloudStore();
    final id = await _addChild('أ');
    await SyncService(uid: 'parentA', store: store).pushChild(id);
    await _freshDevice();
    expect(await SyncService(uid: 'parentB', store: store).pull(), isFalse);
    expect(await ChildRepository().all(), isEmpty);
  });

  group('a child who learns on two phones', () {
    late _Cloud cloud;
    late _Phone mum, dad;
    late int onMum, onDad;

    setUp(() async {
      cloud = _Cloud();
      mum = _Phone();
      dad = _Phone();
      final hers = await mum.open(cloud);
      onMum = await _addChild('نجمة');
      await hers.pushAll();
      await (await dad.open(cloud)).pull();
      onDad = (await ChildRepository().all()).single.id;
    });

    Map<String, dynamic> doc() => cloud.children['u1']!.values.single;
    Future<Child> kid(int id) async => (await ChildRepository().byId(id))!;
    Future<void> finish(int id, String lesson, int stars) =>
        ProgressRepository()
            .complete(childId: id, lessonId: lesson, stars: stars);

    test('keeps the lessons and the stars of both', () async {
      final hers = await mum.open(cloud);
      await finish(onMum, 'mum', 3);
      await hers.pushChild(onMum);
      // فُتح هاتف الأب بلا إنترنت، فلم يعرف بما على السحابة، ثم أرسل ما عليه.
      final his = await dad.open(cloud);
      await finish(onDad, 'dad', 2);
      await his.pushChild(onDad);
      expect((doc()['progress'] as Map).keys, unorderedEquals(['mum', 'dad']));
      expect((doc()['review'] as Map).keys, unorderedEquals(['mum', 'dad']));

      expect(await his.pull(), isTrue);
      expect((await kid(onDad)).stars, 5);
      final again = await mum.open(cloud);
      expect(await again.pull(), isTrue);
      expect((await kid(onMum)).stars, 5);
      expect(await ProgressRepository().isDone(onMum, 'dad'), isTrue);
    });

    test('is in the band the parents chose, on both', () async {
      final hers = await mum.open(cloud);
      await ChildRepository()
          .setBand(onMum, AgeBand.nashia, level: CourseLevel.nashia2);
      await PlacementRepository().save(onMum,
          const Placement(band: AgeBand.nashia, levels: {}, surahs: {112}));
      await hers.pushChild(onMum, chosen: true);
      final his = await dad.open(cloud);
      await finish(onDad, 'dad', 2);
      await his.pushChild(onDad);
      expect(doc()['band_override'], 'nashia');
      expect(doc()['course_level'], CourseLevel.nashia2.key);
      expect(doc()['placement'], isNotEmpty);

      expect(await his.pull(), isTrue);
      expect((await kid(onDad)).bandOverride, AgeBand.nashia);
      expect((await kid(onDad)).courseLevel, CourseLevel.nashia2);
      // وما اختاره الأب على هاتفه بعدها يبقى.
      await ChildRepository().setBand(onDad, AgeBand.atfal);
      await his.pull();
      expect((await kid(onDad)).bandOverride, AgeBand.atfal);
      expect((await kid(onDad)).courseLevel, isNull);
    });

    test('reviews a lesson on one of them only', () async {
      await finish(onDad, 'l1', 2);
      final his = await dad.open(cloud);
      await his.pushAll();
      final hers = await mum.open(cloud);
      await hers.pull();
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(await ReviewRepository().due(onMum, now: tomorrow), ['l1']);
      await ReviewRepository()
          .recordReview(onMum, 'l1', remembered: true, now: tomorrow);
      await hers.pushChild(onMum);

      await dad.open(cloud);
      expect(await ReviewRepository().due(onDad, now: tomorrow), ['l1']);
      expect(await his.pull(), isTrue);
      expect(await ReviewRepository().due(onDad, now: tomorrow), isEmpty);
    });

    test('stays deleted on the phone he was deleted from', () async {
      final hers = await mum.open(cloud);
      final cloudId = (await kid(onMum)).cloudId!;
      await ChildRepository().delete(onMum);
      await hers.deleteChild(cloudId);
      // وهاتف الأب ما زال يعلّمه ويحفظ له نسخته.
      final his = await dad.open(cloud);
      await his.pull();
      await his.pushAll();
      expect(doc()['cloud_id'], cloudId);

      final again = await mum.open(cloud);
      expect(await again.pull(), isFalse);
      expect(await ChildRepository().all(), isEmpty);
    });

    test('loses a seal the parent took off, on both', () async {
      final seals = HifzRepository();
      final hers = await mum.open(cloud);
      await seals.seal(onMum, 112, on: DateTime(2026, 12, 1));
      await seals.seal(onMum, 113, on: DateTime(2026, 12, 1));
      await hers.pushChild(onMum);
      var his = await dad.open(cloud);
      await his.pull();
      expect((await seals.seals(onDad)).keys, unorderedEquals([112, 113]));

      final again = await mum.open(cloud);
      await seals.unseal(onMum, 112);
      await again.unseal(onMum, 112);
      expect((doc()['badges'] as Map).keys, ['hifz_113']);
      // هاتف الأب لم يعرف بعد، فيعيده إلى السحابة مع ما أرسل.
      his = await dad.open(cloud);
      await finish(onDad, 'dad', 2);
      await his.pushChild(onDad);
      await his.pull();
      expect((await seals.seals(onDad)).keys, [113]);
      await his.pushAll();
      await mum.open(cloud);
      await again.pull();
      expect((await seals.seals(onMum)).keys, [113]);

      // وإن ختمها بعد ذلك عاد الختم على الهاتفين.
      await seals.seal(onMum, 112);
      await again.pushChild(onMum);
      await dad.open(cloud);
      await his.pull();
      expect((await seals.seals(onDad)).keys, unorderedEquals([112, 113]));
    });

    test('is read only when the document is whole', () async {
      // حُذف من حساب الأسرة وهاتف الأب يعلّمه، فلم يصل إليه إلا درسه الجديد.
      final his = await dad.open(cloud);
      await his.pull();
      cloud.children['u1']!.clear();
      await finish(onDad, 'dad', 2);
      await his.pushChild(onDad);
      expect(doc().containsKey('nickname'), isFalse);
      final third = await _Phone().open(cloud);
      expect(await third.pull(), isFalse);
      expect(await ChildRepository().all(), isEmpty);
      // ثم يكمله هاتف الأب حين يُفتح.
      final again = await dad.open(cloud);
      await again.pull();
      await again.pushAll();
      final fourth = await _Phone().open(cloud);
      expect(await fourth.pull(), isTrue);
      expect((await ChildRepository().all()).single.nickname, 'نجمة');
    });

    test('is not asked about when nothing is new', () async {
      final his = await dad.open(cloud);
      await finish(onDad, 'dad', 2);
      await his.pull();
      await his.pushAll();
      expect((doc()['progress'] as Map).keys, ['dad']);
      final writes = cloud.writes;
      final again = await dad.open(cloud);
      expect(await again.pull(), isFalse);
      await again.pushAll();
      expect(cloud.writes, writes);
    });
  });

  group('the limits of the family', () {
    final settings = SettingsRepository();

    test('are not undone by a phone that was away', () async {
      final cloud = _Cloud();
      final mum = _Phone(), dad = _Phone();
      final his = await dad.open(cloud);
      await settings.setDailyLimitMinutes(60);
      await his.pushSettings();
      final hers = await mum.open(cloud);
      await hers.pull();
      expect(await settings.dailyLimitMinutes(), 60);
      await settings.setDailyLimitMinutes(20);
      await settings.setSectionEnabled('arabic', false);
      await hers.pushSettings();

      final again = await dad.open(cloud);
      expect(await again.pull(), isTrue);
      await again.pushAll();
      expect(cloud.settings['u1']!['daily_limit_min'], 20);
      expect(await settings.dailyLimitMinutes(), 20);
      expect(await settings.isSectionEnabled('arabic'), isFalse);
      expect(await again.pull(), isFalse);
    });

    test('stay as the parent sets them while the answer is on its way',
        () async {
      final cloud = _Cloud();
      final sync = await _Phone().open(cloud);
      await settings.setDailyLimitMinutes(60);
      await sync.pushSettings();
      cloud
        ..asked = Completer()
        ..answer = Completer();
      final pulling = sync.pull();
      await cloud.asked!.future;
      await settings.setDailyLimitMinutes(20);
      await sync.pushSettings();
      cloud.answer!.complete();
      await pulling;
      expect(await settings.dailyLimitMinutes(), 20);
      expect(cloud.settings['u1']!['daily_limit_min'], 20);
    });
  });
}
