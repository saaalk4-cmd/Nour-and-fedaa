import 'dart:async';
import 'dart:io';

import 'package:buraq/app.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/pin_entry.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// ينتظر في الوقت الحقيقي والشاشة تتحرك.
Future<void> wait(WidgetTester t, int ms) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// يلتقط `tool/ci/phone.sh` شاشة الهاتف كلها حين يرى هذا السطر.
Future<void> shot(WidgetTester t, String name) async {
  await wait(t, 1200);
  debugPrint('BURAQ shot $name');
  await wait(t, 2500);
}

Future<void> until(
    WidgetTester t, String what, FutureOr<bool> Function() happened,
    {int seconds = 40}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!await happened()) {
    if (DateTime.now().isAfter(end)) {
      await shot(t, 'stuck');
      fail('لم يحدث خلال $seconds ثانية: $what');
    }
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> seen(WidgetTester t, Finder f, {int seconds = 40}) =>
    until(t, '$f', () => f.evaluate().isNotEmpty, seconds: seconds);

Future<void> tap(WidgetTester t, Finder f) async {
  await seen(t, f);
  await wait(t, 500); // تنتهي حركة الدخول
  await t.ensureVisible(f.first);
  await wait(t, 300);
  await t.tap(f.first);
  await wait(t, 500);
}

Future<void> typePin(WidgetTester t) async {
  await seen(t, find.byType(PinEntry));
  for (final d in ['1', '2', '3', '4']) {
    await tap(
        t, find.descendant(of: find.byType(PinEntry), matching: find.text(d)));
  }
}

Future<bool> online() async {
  try {
    final s = await Socket.connect('cdn.islamic.network', 443,
        timeout: const Duration(seconds: 3));
    s.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

/// رحلة أسرة جديدة على هاتف أندرويد بالإضافات الحقيقية كلها: قاعدة البيانات
/// والملفات والصوت والميكروفون والإنترنت. يشغّلها `tool/ci/phone.sh walk`، وهو
/// من يلتقط الصور ويعطي الإذن ويقطع الإنترنت حين تُطبع سطور «BURAQ».
///
/// الحساب محلي على الهاتف، فلا يُنشأ شيء في Firebase.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('a new family signs up, and the child memorises without internet',
      (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        childDraftProvider.overrideWith((_) => ChildDraft(
            nickname: 'نجمة',
            birthYear: DateTime.now().year - 6,
            birthMonth: 1)),
      ],
      child: const BuraqApp(),
    ));
    final app = ProviderScope.containerOf(t.element(find.byType(BuraqApp)));
    final router = app.read(routerProvider);

    // التسجيل.
    await seen(t, find.text('ابدأ'));
    await shot(t, 'welcome');
    await tap(t, find.text('ابدأ'));
    await seen(t, find.byKey(const Key('email_field')));
    await t.enterText(
        find.byKey(const Key('email_field')), 'parent@example.com');
    await t.enterText(find.byKey(const Key('password_field')), '123456');
    await shot(t, 'account');
    await tap(t, find.text('إنشاء الحساب'));
    await typePin(t);
    await typePin(t);
    await seen(t, find.text('التالي'));
    await shot(t, 'child');
    await tap(t, find.text('التالي'));
    await tap(t, find.text('تأكيد'));
    await tap(t, find.text('تخطَّ الآن'));
    await tap(t, find.text('ادخل إلى الرئيسية'));
    await seen(t, find.text('ابدأ أول درس'));
    await shot(t, 'home');

    // صوت الدرس من داخل التطبيق: زر «التالي» يظهر بعد سماعه كله.
    await tap(t, find.text('ابدأ أول درس'));
    await seen(t, find.byKey(const Key('listen_button')));
    await shot(t, 'lesson');
    await tap(t, find.byKey(const Key('listen_button')));
    await seen(t, find.byKey(const Key('next_button')));

    // كل شاشة تُفتح بلا خطأ، ويُجمع ما فيها من أخطاء ليُرى كله مرة واحدة.
    final child = (await app.read(childrenProvider.future)).single.id;
    final problems = <String>[];
    void note(String where) {
      final e = t.takeException();
      if (e != null) problems.add('$where: $e');
    }

    note('sign_up');
    for (final (name, path) in [
      ('session', '/session/1'),
      ('map', '/course'),
      ('sky', '/hifz'),
      ('quran', '/section/quran'),
      ('stories', '/stories'),
      ('story', '/story/s_nuh'),
      ('garden', '/garden'),
      ('coloring', '/coloring'),
      ('achievements', '/achievements'),
      ('gate', '/parent'),
      ('dashboard', '/parent/dashboard'),
      ('corner', '/parent/about'),
      ('report', '/parent/report/$child'),
    ]) {
      router.go(path);
      await shot(t, name);
      note(name);
    }

    // «اسمع وردّد»: سورة الإخلاص كلها، ثم الفانوس المنوّر.
    Future<void> hearIkhlas(String name) async {
      router.go('/home');
      await wait(t, 800);
      unawaited(router.push('/hifz/112'));
      await tap(t, find.byKey(const Key('practice_times_1')));
      await seen(t, find.byKey(const Key('ayahs')));
      await tap(t, find.byKey(const Key('surah_play')));
      await shot(t, name);
      await seen(t, find.byKey(const Key('practice_done')), seconds: 120);
      note(name);
    }

    await hearIkhlas('recitation');
    final ikhlas = await app.read(quranSourceProvider).surah(112);
    expect(await app.read(ayahAudioCacheProvider).hasAll(ikhlas.recitation),
        isTrue,
        reason: 'التلاوة لم تُحفظ على الهاتف');

    debugPrint('BURAQ offline');
    await until(t, 'انقطع الإنترنت', () async => !await online());
    await hearIkhlas('recitation_offline');
    final sky = await app.read(hifzRepositoryProvider).sky(child);
    expect(sky.bySurah(112)!.days, 1, reason: 'لم يُحسب يوم التدريب');

    // «سمّعني»: يسجّل الطفل تلاوته ويسمع نفسه.
    debugPrint('BURAQ grant');
    await wait(t, 3000);
    unawaited(router.push('/recite/112'));
    final record = find.byKey(const Key('recite_record'));
    await tap(t, record);
    await shot(t, 'recording');
    await tap(t, record);
    await seen(t, find.text('كيف كانت تلاوتك؟'));
    await tap(t, find.byKey(const Key('recite_playback')));
    await until(t, 'انتهى تسجيل الطفل',
        () => find.byIcon(Icons.graphic_eq).evaluate().isEmpty);
    await shot(t, 'recorded');
    note('recite');

    expect(problems, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
