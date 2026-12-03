import 'dart:convert';
import 'dart:io';

import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:citizenshipnz/features/account/services/entry_choice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_welcome_test.dart' show boot, restart, tap;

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
    expect(find.text('Continue as Guest'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Know exactly when you can apply'), findsNothing, reason: 'not straight to setup');
    for (final key in _existing.keys.where((k) => k.startsWith('cnz.'))) {
      expect(prefs.containsKey(key), isFalse, reason: '$key must not survive a reset');
    }
    expect(prefs.getString('unrelated.technical.setting'), 'keep');
    expect(snapshots.last['status'], 'missing', reason: 'the widget no longer shows the old figures');
    expect(snapshots.last['earliestIso'], isNull);
    expect(snapshots.last['visaIso'], isNull);
  }

  testWidgets('Profile reset: cancelling changes nothing; confirming returns to Welcome, also after a restart', (t) async {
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
    expect(prefs.getString(entryChoiceStoreKey), 'guest');
    expect(find.text('Continue as Guest'), findsNothing);

    await t.tap(reset);
    await t.pumpAndSettle();
    await t.tap(find.text('RESET'));
    await t.pumpAndSettle();
    await expectEntryState(t, prefs);

    await restart(t, prefs);
    expect(find.text('Continue as Guest'), findsOneWidget);
    await tap(t, 'Continue as Guest');
    expect(find.text('Know exactly when you can apply'), findsOneWidget);
    sem.dispose();
  });

  testWidgets('Settings "Clear all local data" returns to Welcome too', (t) async {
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

  testWidgets('create account validates, reveals passwords on request, reports unavailable and stores nothing', (t) async {
    final prefs = await boot(t, {});
    await tap(t, 'Create Account');
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    await t.enterText(fields.at(1), 'a@b.co');
    await t.enterText(fields.at(2), 'long enough');
    await t.enterText(fields.at(3), 'different one');
    await tap(t, 'Create account');
    expect(find.text("The passwords don't match."), findsOneWidget);
    expect(t.widget<TextField>(fields.at(2)).obscureText, isTrue);
    await t.ensureVisible(find.byTooltip('Show password'));
    await t.tap(find.byTooltip('Show password'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(fields.at(2)).obscureText, isFalse);
    expect(t.widget<TextField>(fields.at(2)).enableSuggestions, isFalse);
    expect(t.widget<TextField>(fields.at(3)).obscureText, isTrue);
    await t.enterText(fields.at(3), 'long enough');
    await tap(t, 'Create account');
    expect(find.textContaining("Account services aren't available yet"), findsWidgets);
    expect(find.textContaining("You're signed in"), findsNothing);
    expect(prefs.getKeys(), isEmpty);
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
