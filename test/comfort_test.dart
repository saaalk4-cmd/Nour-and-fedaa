import 'package:buraq/app.dart';
import 'package:buraq/core/feedback/sfx.dart';
import 'package:buraq/data/providers.dart';
import 'package:buraq/data/repositories/settings_repository.dart';
import 'package:buraq/features/parent/parent_card.dart';
import 'package:buraq/features/parent/parent_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemSettings extends SettingsRepository {
  final m = <String, String>{};
  @override
  Future<String?> read(String key) async => m[key];
  @override
  Future<void> write(String key, String value) async => m[key] = value;
  @override
  Future<bool> sfxEnabled() async => true;
  @override
  Future<void> setCalmMode(bool on) async => m['calm_mode'] = on ? '1' : '0';
  @override
  Future<void> setBigText(bool on) async => m['big_text'] = on ? '1' : '0';
}

void main() {
  tearDown(() => Sfx.enabled = true);

  testWidgets('calm mode silences effects and big text is saved', (t) async {
    final settings = _MemSettings();
    final c = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(settings)]);
    addTearDown(c.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: Scaffold(body: ComfortSwitches())),
    ));
    await t.tap(find.byKey(const Key('calm_switch')));
    await t.pump();
    expect(c.read(calmModeProvider), isTrue);
    expect(Sfx.enabled, isFalse);
    expect(settings.m['calm_mode'], '1');

    await t.tap(find.byKey(const Key('big_text_switch')));
    await t.pump();
    expect(c.read(bigTextProvider), isTrue);
    expect(settings.m['big_text'], '1');

    await t.tap(find.byKey(const Key('calm_switch')));
    await t.pump();
    expect(Sfx.enabled, isTrue);
  });

  testWidgets('every row of a parents\' card starts at the card\'s edge',
      (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [settingsRepositoryProvider.overrideWithValue(_MemSettings())],
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ParentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('التذكير'),
                  const ListTile(title: Text('قسم الوالدين')),
                  SwitchListTile(
                      title: const Text('ملخص الأسبوع'),
                      value: true,
                      onChanged: (_) {}),
                  const ComfortSwitches(),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    final heading = t.getTopRight(find.text('التذكير')).dx;
    for (final row in [
      find.text('قسم الوالدين'),
      find.text('ملخص الأسبوع'),
      find.text('يكبّر الكلام في كل التطبيق'),
      find.textContaining('بلا حركة ولا أصوات تفاعل'),
    ]) {
      expect(t.getTopRight(row).dx, heading, reason: '$row');
    }
  });
}
