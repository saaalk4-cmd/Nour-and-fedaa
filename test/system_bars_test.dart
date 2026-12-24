import 'dart:convert';
import 'dart:io';

import 'package:buraq/app.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/emoji3d.dart';
import 'package:buraq/data/db/app_database.dart';
import 'package:buraq/data/models/child.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/quran/quran_source.dart';
import 'package:buraq/data/recitation/recitation_store.dart';
import 'package:buraq/data/recitation/voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/app_font.dart';
import 'helpers/every_screen.dart';
import 'helpers/fake_phone_audio.dart';
import 'helpers/font_glyphs.dart';

const _screen = Size(360, 740);

/// شريط الساعة والبطارية، وأزرار الرجوع والرئيسية الثلاثة.
const _top = 40.0, _bottom = 48.0;

List<Map<String, dynamic>> _editions(int n) =>
    ((jsonDecode(File('test/fixtures/alquran_surah_$n.json').readAsStringSync())
            as Map)['data'] as List)
        .cast<Map<String, dynamic>>();

class _Quran implements QuranSource {
  final _one = parseSurah(112, _editions(112), fatiha: _editions(1));
  @override
  Future<Surah> surah(int number) async => _one;
}

/// هاتف بلا ميكروفون.
class _NoMic implements VoiceRecorder {
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<void> start(String path) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

/// دائرة انتظار، لا دائرة تقدّم.
final _loading = find.byWidgetPredicate(
    (w) => w is CircularProgressIndicator && w.value == null);

/// حتى يثبت ما على الشاشة: القراءة من قاعدة البيانات والملفات حقيقية.
Future<void> _settle(WidgetTester t) async {
  var same = 0, last = -1;
  for (var i = 0; i < 250 && same < 3; i++) {
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
    await t.pump(const Duration(milliseconds: 150));
    final n = t.allElements.length;
    same = n == last && _loading.evaluate().isEmpty ? same + 1 : 0;
    last = n;
  }
}

/// تُمرَّر كل القوائم إلى آخرها (أو أولها).
Future<void> _scroll(WidgetTester t, {required bool toEnd}) async {
  for (var pass = 0; pass < 3; pass++) {
    for (final e in find.byType(Scrollable).evaluate()) {
      final s = (e as StatefulElement).state as ScrollableState;
      final p = s.position;
      if (axisDirectionToAxis(s.axisDirection) != Axis.vertical ||
          !p.hasContentDimensions) {
        continue;
      }
      p.jumpTo(toEnd ? p.maxScrollExtent : p.minScrollExtent);
    }
    await t.pump(const Duration(milliseconds: 60));
  }
}

/// ما يُلمس أو يُقرأ وهو تحت شريط من شريطي الهاتف.
Set<String> _hidden(WidgetTester t, {required bool atEnd}) {
  final out = <String>{};
  void check(Element e, String what) {
    final box = e.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final r = box.localToGlobal(Offset.zero) & box.size;
    // خارج الشاشة، أو خلفية كبيرة تُلمس كلها.
    if (r.isEmpty ||
        r.bottom <= 0 ||
        r.top >= _screen.height ||
        r.height > _screen.height / 2) {
      return;
    }
    final below = r.bottom - (_screen.height - _bottom), above = _top - r.top;
    if (atEnd && below > 3)
      out.add('$what تحت أزرار الهاتف بـ${below.round()}');
    if (!atEnd && above > 3)
      out.add('$what تحت شريط الساعة بـ${above.round()}');
  }

  String words(Element e) {
    final found = <String>[];
    void walk(Element x) {
      final w = x.widget;
      if (w is Text && (w.data ?? '').trim().isNotEmpty) found.add(w.data!);
      if (found.isEmpty) x.visitChildren(walk);
    }

    walk(e);
    return '${e.widget.key ?? ''} «${found.join()}»';
  }

  for (final e in find
      .byWidgetPredicate((w) =>
          (w is GestureDetector && w.onTap != null) ||
          (w is InkResponse && w.onTap != null))
      .evaluate()) {
    check(e, 'زر ${words(e)}');
  }
  for (final e in find
      .byWidgetPredicate((w) => w is Text && (w.data ?? '').trim().isNotEmpty)
      .evaluate()) {
    check(e, 'كلام ${words(e)}');
  }
  return out;
}

/// ما تركه التطبيق لخطوط الهاتف: رمز لا يعرفه القديم، أو كلام بخط غير خطنا.
Set<String> _byPhone(WidgetTester t) {
  final out = <String>{};
  void walk(InlineSpan span, String? family) {
    if (span is! TextSpan) return;
    final font = span.style?.fontFamily ?? family;
    final text = span.text ?? '';
    if (text.characters.any(isEmoji)) out.add('رمز بخط الهاتف في «$text»');
    if (text.trim().isNotEmpty && !_fonts.contains(font)) {
      out.add('كلام بخط الهاتف: «$text»');
    } else if (appGlyphs.containsKey(font)) {
      final lost = notDrawn(text, font!).join(' ');
      if (lost.isNotEmpty) out.add('حرف بخط الهاتف ($lost) في «$text»');
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, font);
    }
  }

  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    walk(p.text, null);
  }
  return out;
}

const _fonts = {'Baloo', 'AmiriQuran', 'MaterialIcons'};

/// حروف تطفو في كل الشاشة: لا بأس أن تمر خلف الشريط.
const _floats = {'/balloons'};

void main() {
  setUpAll(() async {
    await loadAppFont();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<void> check(
      WidgetTester t, int age, List<String> Function(int child) screens) async {
    t.view.physicalSize = _screen * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: _top * 2, bottom: _bottom * 2);
    t.view.viewPadding =
        const FakeViewPadding(top: _top * 2, bottom: _bottom * 2);
    addTearDown(t.view.reset);
    rootBundle.clear(); // ما حفظه اختبار قبله لا يصل إلى هذا أبدًا
    FakePhoneAudio();
    final dir = Directory.systemTemp.createTempSync('buraq_bars');
    final app = ProviderContainer(overrides: [
      quranSourceProvider.overrideWithValue(_Quran()),
      voiceRecorderProvider.overrideWithValue(_NoMic()),
      recitationStoreProvider
          .overrideWithValue(RecitationStore(baseDir: () async => dir)),
    ]);
    addTearDown(app.dispose);
    late int child;
    await t.runAsync(() async {
      await AppDatabase.instance.close();
      await databaseFactory.setDatabasesPath(dir.path);
      final settings = app.read(settingsRepositoryProvider);
      await settings.write('account_email', 'parent@example.com');
      await settings.setPin('1234');
      child = await app.read(childRepositoryProvider).add(ChildDraft(
          nickname: 'نجمة',
          birthYear: DateTime.now().year - age,
          birthMonth: 1));
    });
    app.read(selectedChildIdProvider.notifier).state = child;
    await t.pumpWidget(
        UncontrolledProviderScope(container: app, child: const BuraqApp()));
    await _settle(t);

    final problems = <String>{};
    for (final path in screens(child)) {
      app.read(routerProvider).go(path);
      await _settle(t);
      final error = t.takeException();
      if (error != null) problems.add('$path: خطأ $error');
      if (_loading.evaluate().isNotEmpty) problems.add('$path: لم تُحمَّل');
      problems.addAll(_byPhone(t).map((p) => '$path: $p'));
      if (_floats.contains(path)) continue;
      final here = _hidden(t, atEnd: false);
      await _scroll(t, toEnd: true);
      here.addAll(_hidden(t, atEnd: true));
      await _scroll(t, toEnd: false);
      problems.addAll(here.map((p) => '$path: $p'));
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
    await t.pumpWidget(const SizedBox());
    await _settle(t); // ما بدأ من الحفظ ينتهي، وإلا بقيت القاعدة مقفلة
    await t.runAsync(() => AppDatabase.instance.close());
  }

  for (final age in [3, 6, 9, 13]) {
    testWidgets(
        'at age $age nothing hides under the phone\'s bars, and no word or '
        'emoji is left to its fonts',
        (t) => check(t, age, (_) => screensForAge(age)),
        timeout: const Timeout(Duration(minutes: 3)));
  }

  testWidgets(
      'on the other screens nothing hides under the phone\'s bars, and no '
      'word or emoji is left to its fonts',
      (t) => check(t, 9, screensForAll),
      timeout: const Timeout(Duration(minutes: 3)));

  test('every route of the app is on the list', () {
    final app = ProviderContainer();
    addTearDown(app.dispose);
    final listed = [
      for (final age in [3, 6, 9, 13]) ...screensForAge(age),
      ...screensForAll(1),
    ];
    final missing = [
      for (final r
          in app.read(routerProvider).configuration.routes.whereType<GoRoute>())
        if (!listed.any(
            RegExp('^${r.path.replaceAll(RegExp(r':\w+'), '[^/]+')}\$')
                .hasMatch))
          r.path
    ];
    expect(missing, isEmpty,
        reason: 'أضفها إلى test/helpers/every_screen.dart');
  });
}
