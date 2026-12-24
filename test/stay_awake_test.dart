import 'package:buraq/app.dart';
import 'package:buraq/core/feedback/one_voice.dart';
import 'package:buraq/core/router/app_router.dart';
import 'package:buraq/core/widgets/stay_awake.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Voice implements LongSound {
  final log = <String>[];
  @override
  void pause() => log.add('وقف');
  @override
  void resume() => log.add('أكمل');
  @override
  Future<void> stop() async => log.add('انتهى');
}

/// الطفل يسمع ويردّد ويقرأ دقائق بلا لمس، فلا تنطفئ الشاشة في وسطها، ولا تبقى
/// مضاءة على هاتف تُرك. ومن غادر التطبيق لا يسمعه.
void main() {
  /// ما طُلب من الهاتف: أبقِ الشاشة (true) أو كما تشاء (false).
  late List<bool> lamp;
  late _Voice voice;

  setUp(() {
    final before = StayAwake.lamp;
    addTearDown(() => StayAwake.lamp = before);
    lamp = [];
    StayAwake.lamp = (on) async => lamp.add(on);
    voice = _Voice();
  });
  tearDown(() {
    OneVoice.show();
    OneVoice.end(voice);
  });

  Future<void> open(WidgetTester t) => t.pumpWidget(const MaterialApp(
      home: StayAwake(child: Scaffold(body: Center(child: Text('قصة'))))));

  const most = Duration(seconds: 119), little = Duration(seconds: 2);

  testWidgets('the screen stays on for two minutes after a touch', (t) async {
    await open(t);
    expect(lamp, [true]);
    await t.pump(most);
    await t.tap(find.text('قصة'));
    await t.pump(most);
    expect(lamp, [true]);
    await t.pump(little);
    expect(lamp, [true, false]);
    await t.tap(find.text('قصة'));
    expect(lamp, [true, false, true]);
  });

  testWidgets('a voice keeps it on however long, and two minutes after',
      (t) async {
    await open(t);
    OneVoice.start(voice);
    await t.pump(const Duration(minutes: 20));
    expect(lamp, [true]);
    OneVoice.end(voice);
    await t.pump(most);
    expect(lamp, [true]);
    await t.pump(little);
    expect(lamp, [true, false]);
    // وصوت يبدأ وحده بعد أن خفتت الشاشة يعيدها.
    OneVoice.start(voice);
    expect(lamp, [true, false, true]);
  });

  testWidgets('listening before sleep leaves the screen to the phone',
      (t) async {
    addTearDown(() => OneVoice.overnight.value = false);
    await open(t);
    OneVoice.overnight.value = true;
    expect(lamp, [true, false]);
    OneVoice.start(voice);
    await t.tap(find.text('قصة'));
    await t.pump(most);
    expect(lamp, [true, false]);
    OneVoice.end(voice);
    OneVoice.overnight.value = false;
    expect(lamp, [true, false, true]);
  });

  testWidgets('the phone is left as it was when the app closes', (t) async {
    await open(t);
    await t.pumpWidget(const SizedBox());
    expect(lamp, [true, false]);
    OneVoice.start(voice);
    expect(lamp, [true, false]);
  });

  testWidgets('a voice waits for a child who left, not for a dialog',
      (t) async {
    await open(t);
    OneVoice.start(voice);
    // نافذة إذن الميكروفون فوق التطبيق، وهو ما زال يُرى.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(voice.log, isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(voice.log, ['وقف']);
    await t.pump(const Duration(minutes: 5));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(voice.log, ['وقف', 'أكمل']);
    expect(lamp, [true]);
  });

  testWidgets('coming back to a quiet screen lights it again', (t) async {
    await open(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(minutes: 5));
    expect(lamp, [true, false]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(lamp, [true, false, true]);
  });

  testWidgets('a phone that refuses changes nothing for the child', (t) async {
    StayAwake.lamp = (_) async => throw PlatformException(code: 'no');
    await open(t);
    await t.tap(find.text('قصة'));
    await t.pump(const Duration(minutes: 3));
    expect(find.text('قصة'), findsOneWidget);
  });

  testWidgets('it covers the whole app', (t) async {
    await t.pumpWidget(ProviderScope(overrides: [
      routerProvider.overrideWithValue(GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) =>
                const Scaffold(body: Center(child: Text('الدرس')))),
      ])),
    ], child: const BuraqApp()));
    await t.pump();
    expect(lamp, [true]);
    await t.pump(const Duration(minutes: 3));
    expect(lamp, [true, false]);
    await t.tap(find.text('الدرس'));
    expect(lamp, [true, false, true]);
  });
}
