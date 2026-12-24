import 'dart:io';

import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/listening.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// ما يجده كل طفل في «ركن الاستماع»، من ملفات التطبيق نفسها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late ProviderContainer box;
  setUp(() async {
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath(
        Directory.systemTemp.createTempSync('buraq_shelf').path);
    box = ProviderContainer();
  });
  tearDown(() => box.dispose());

  Future<ListeningShelf> shelfOf(int age) async {
    final child = await box.read(childRepositoryProvider).add(ChildDraft(
        nickname: 'نجمة', birthYear: DateTime.now().year - age, birthMonth: 1));
    box.read(selectedChildIdProvider.notifier).state = child;
    return box.read(listeningShelfProvider.future);
  }

  test('a six-year-old: all the surahs, and the stories that are read aloud',
      () async {
    final shelf = await shelfOf(6);
    expect(shelf.surahs, hasLength(38));
    expect(shelf.surahs.first.title, 'سورة الفاتحة');
    expect(shelf.surahs[1].surah, 114);
    final band = await box.read(storiesProvider(AgeBand.atfal).future);
    expect(shelf.stories, isNotEmpty);
    expect(shelf.stories.map((s) => s.story.id), [
      for (final s in band)
        if (s.narrated) s.id
    ]);
    expect(shelf.stories.length, lessThan(band.length));
    // سورة حصتها الأولى.
    expect(shelf.today, isNotNull);
    expect((shelf.first! as SurahPiece).surah, shelf.today);
  });

  test('a teenager: the surahs alone', () async {
    final shelf = await shelfOf(13);
    expect(shelf.surahs, hasLength(38));
    expect(shelf.stories, isEmpty);
  });

  test('a toddler: the surahs of its lessons', () async {
    final shelf = await shelfOf(3);
    expect([for (final s in shelf.surahs) s.surah],
        [1, 114, 113, 112, 110, 108, 103]);
    expect(shelf.stories, isEmpty);
  });

  test('parents who hid the Quran section find the stories alone', () async {
    await box
        .read(settingsRepositoryProvider)
        .setSectionEnabled(SectionIds.quran, false);
    final shelf = await shelfOf(6);
    expect(shelf.surahs, isEmpty);
    expect(shelf.first, shelf.stories.first);
    // والبراعم لا يحكمهم إخفاء الأقسام.
    expect((await shelfOf(3)).surahs, isNotEmpty);
  });

  test('a child moved to another age finds its own list at once', () async {
    final child = await box.read(childRepositoryProvider).add(ChildDraft(
        nickname: 'نجمة', birthYear: DateTime.now().year - 6, birthMonth: 1));
    box.read(selectedChildIdProvider.notifier).state = child;
    // الباب مفتوح في الرئيسية تحت لوحة ولي الأمر.
    box.listen(listeningShelfProvider, (_, __) {});
    expect((await box.read(listeningShelfProvider.future)).stories, isNotEmpty);
    await box.read(childRepositoryProvider).setBand(child, AgeBand.murahiqun);
    box.invalidate(selectedChildProvider);
    expect((await box.read(listeningShelfProvider.future)).stories, isEmpty);
  });

  test('how long to listen is remembered', () async {
    final settings = box.read(settingsRepositoryProvider);
    expect(await settings.listeningMinutes(), 30);
    await settings.setListeningMinutes(45);
    expect(await settings.listeningMinutes(), 45);
    await settings.write('listen_minutes', 'كلام');
    expect(await settings.listeningMinutes(), 30);
  });
}
