import 'dart:async';

import 'package:buraq/core/widgets/brand_mark.dart';
import 'package:buraq/core/widgets/when_ready.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _one = StateProvider<Completer<int>>((_) => Completer());
final _two = StateProvider<Completer<int>>((_) => Completer());
final _first = FutureProvider((ref) => ref.watch(_one).future);
final _second = FutureProvider((ref) => ref.watch(_two).future);

/// بطاقتان تنتظر كل منهما بياناتها، ولا تظهران إلا معًا.
void main() {
  late ProviderContainer app;

  Future<void> open(WidgetTester t,
      {Duration? patience = WhenReady.usual}) async {
    app = ProviderContainer();
    addTearDown(app.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: app,
      child: MaterialApp(
        home: WhenReady(
          data: [_first, _second],
          patience: patience,
          waiting: const Text('انتظار'),
          child: const Text('الصفحة'),
        ),
      ),
    ));
  }

  final waiting = find.text('انتظار'), page = find.text('الصفحة');

  testWidgets('a page waits for the last of its data', (t) async {
    await open(t);
    expect(waiting, findsOneWidget);
    app.read(_one).complete(1);
    await t.pump();
    await t.pump();
    expect(waiting, findsOneWidget, reason: 'the second has not come');
    expect(page, findsNothing);
    app.read(_two).complete(2);
    await t.pump();
    await t.pump();
    expect(page, findsOneWidget);
    expect(waiting, findsNothing);
  });

  testWidgets('a page that is open does not go away while data is renewed',
      (t) async {
    await open(t);
    app.read(_one).complete(1);
    app.read(_two).complete(2);
    await t.pump();
    await t.pump();
    expect(page, findsOneWidget);
    app.read(_one.notifier).state = Completer();
    await t.pump();
    expect(app.read(_first).isLoading, isTrue);
    expect(page, findsOneWidget);
  });

  testWidgets('what could not be read does not hold the rest', (t) async {
    await open(t);
    app.read(_one).completeError('no file');
    app.read(_two).complete(2);
    await t.pump();
    await t.pump();
    expect(page, findsOneWidget);
  });

  testWidgets('what is late for too long does not hold the rest', (t) async {
    await open(t);
    app.read(_one).complete(1);
    await t.pump(WhenReady.usual - const Duration(milliseconds: 100));
    expect(page, findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(page, findsOneWidget);
  });

  testWidgets('what means nothing without its data waits for it', (t) async {
    await open(t, patience: null);
    app.read(_one).complete(1);
    await t.pump(WhenReady.usual * 10);
    expect(page, findsNothing);
    app.read(_two).complete(2);
    await t.pump();
    await t.pump();
    expect(page, findsOneWidget);
  });

  testWidgets('leaving before the data comes leaves nothing behind', (t) async {
    await open(t);
    await t.pumpWidget(const SizedBox());
    await t.pump(WhenReady.usual * 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('the brand has its room before its picture is read', (t) async {
    imageCache.clear();
    await t.pumpWidget(
        const MaterialApp(home: Center(child: BrandMark(width: 128))));
    expect(t.getSize(find.byType(BrandMark)), const Size(128, 57));
  });
}
