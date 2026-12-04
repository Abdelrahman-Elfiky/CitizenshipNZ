import 'dart:convert';
import 'dart:io';

import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_helper.dart';

/// Any attempt to open a network connection fails the test: guest mode must not need one.
class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => throw StateError('network used in guest mode');
}

const _existing = <String, Object>{
  'cnz.account.entry.v1': 'guest',
  'cnz.profile.v1': '{"onboarded":true,"firstName":"Sam","email":"sam@example.com","noTravel":true}',
  'cnz.calculator.v1': '{"visaIso":"2022-01-01","trips":[]}',
  'cnz.entries.v1': '{"v":1,"selectedId":"e1","entries":[{"id":"e1","visaIso":"2022-01-01","trips":[]}]}',
  'cnz.checklist.v1': '{"method":"online","checked":{"x":true},"notes":{}}',
  'cnz.sync.v1': '{"userId":"u"}',
  'unrelated.technical.setting': 'keep',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const widgetChannel = MethodChannel('nz.citizenship/widget');
  final snapshots = <Map<String, dynamic>>[];

  setUp(() {
    snapshots.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(widgetChannel, (call) async {
      if (call.method == 'update') snapshots.add(jsonDecode(call.arguments as String) as Map<String, dynamic>);
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(widgetChannel, null));

  Future<void> openProfile(WidgetTester t) async {
    await t.tap(find.bySemanticsLabel(RegExp('^Profile, tab ')));
    await t.pumpAndSettle();
  }

  Future<void> expectEntryState(WidgetTester t, SharedPreferences prefs) async {
    expect(find.text('Know exactly when you can apply'), findsOneWidget, reason: 'back to setup');
    for (final key in _existing.keys.where((k) => k.startsWith('cnz.'))) {
      expect(prefs.containsKey(key), isFalse, reason: '$key must not survive a reset');
    }
    expect(prefs.getString('unrelated.technical.setting'), 'keep');
    expect(snapshots.last['status'], 'missing', reason: 'the widget no longer shows the old figures');
    expect(snapshots.last['earliestIso'], isNull);
    expect(snapshots.last['visaIso'], isNull);
  }

  testWidgets('Profile reset: cancelling changes nothing; confirming returns to setup, also after a restart', (t) async {
    final sem = t.ensureSemantics();
    final prefs = await boot(t, _existing);
    await openProfile(t);
    final reset = find.text('Reset profile and start again');
    await t.scrollUntilVisible(reset, 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(reset);
    await t.pumpAndSettle();
    await t.tap(reset);
    await t.pumpAndSettle();
    expect(find.text('Reset profile?'), findsOneWidget);
    await t.tap(find.text('CANCEL'));
    await t.pumpAndSettle();
    expect(prefs.getString('cnz.calculator.v1'), contains('2022-01-01'));

    await t.tap(reset);
    await t.pumpAndSettle();
    await t.tap(find.text('RESET'));
    await t.pumpAndSettle();
    await expectEntryState(t, prefs);

    await restart(t, prefs);
    expect(find.text('Know exactly when you can apply'), findsOneWidget);
    sem.dispose();
  });

  testWidgets('Settings "Clear all local data" returns to setup too', (t) async {
    final sem = t.ensureSemantics();
    final prefs = await boot(t, _existing);
    await openProfile(t);
    final settings = find.text('Settings');
    await t.scrollUntilVisible(settings, 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(settings);
    await t.pumpAndSettle();
    await t.tap(settings);
    await t.pumpAndSettle();
    final clear = find.widgetWithText(AppButton, 'Clear all local data');
    await t.scrollUntilVisible(clear, 300, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(clear);
    await t.pumpAndSettle();
    await t.tap(clear);
    await t.pumpAndSettle();
    await t.tap(find.text('CLEAR ALL'));
    await t.pumpAndSettle();
    await expectEntryState(t, prefs);
    sem.dispose();
  });

  testWidgets('first launch opens setup directly, with no account prompt', (t) async {
    final prefs = await boot(t, {});
    expect(find.text('Know exactly when you can apply'), findsOneWidget);
    for (final label in ['Continue as Guest', 'Sign In', 'Create Account']) {
      expect(find.text(label), findsNothing);
    }
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('data saved by a build with accounts is kept and opens on the dashboard', (t) async {
    final sem = t.ensureSemantics();
    final prefs = await boot(t, _existing);
    for (final e in _existing.entries.where((e) => e.key != 'cnz.entries.v1' && e.key != 'cnz.calculator.v1')) {
      expect(prefs.getString(e.key), e.value, reason: e.key);
    }
    expect(prefs.getString('cnz.calculator.v1'), contains('2022-01-01'));
    expect(snapshots.last['visaIso'], '2022-01-01');
    await openProfile(t);
    expect(find.text('Sign In'), findsNothing);
    expect(find.text('Create Account'), findsNothing);
    sem.dispose();
  });

  testWidgets('guest mode never opens a network connection', (t) async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previous);
    final sem = t.ensureSemantics();
    await boot(t, _existing);
    for (final tab in ['History', 'Planner', 'Guides', 'Profile', 'Dashboard']) {
      await t.tap(find.bySemanticsLabel(RegExp('^$tab, tab ')));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
    sem.dispose();
  });
}
