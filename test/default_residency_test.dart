import 'dart:convert';

import 'package:citizenshipnz/app/app.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:flutter/material.dart';
import 'wheel_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'welcome_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Today extends TodayNotifier {
  @override
  String build() => '2026-11-25';
}

Future<ProviderContainer> boot(WidgetTester t, SharedPreferences prefs) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs), todayProvider.overrideWith(_Today.new)]);
  addTearDown(c.dispose);
  await t.runAsync(() => c.read(contentProvider.future));
  await t.pumpWidget(UncontrolledProviderScope(container: c, child: const CitizenshipApp()));
  await t.pump(const Duration(milliseconds: 1500));
  await t.pumpAndSettle(const Duration(milliseconds: 100));
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the first setup page opens on 01 / 01 / 2022 as a real saved value, with no empty-date error', (t) async {
    SharedPreferences.setMockInitialValues({});
    final c = await boot(t, await SharedPreferences.getInstance());
    await passWelcome(t);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    expect(wheelsShow(t), '01 / 01 / 2022');
    expect(find.text('DD'), findsOneWidget);
    expect(find.text('YYYY'), findsOneWidget);
    expect(c.read(calculatorProvider).visaIso, '2022-01-01', reason: 'initialised in state, not just shown');
    expect(find.text('Enter the date your resident visa was granted.'), findsNothing);
    expect(c.read(eligibilityProvider)!.visaIso, '2022-01-01', reason: 'the eligibility calculator receives it');
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString('cnz.calculator.v1')!) as Map<String, dynamic>;
    expect(saved['visaIso'], '2022-01-01', reason: 'persisted in local storage');
  });

  testWidgets('pressing Continue without touching the date saves 01/01/2022 and moves on', (t) async {
    SharedPreferences.setMockInitialValues({});
    final c = await boot(t, await SharedPreferences.getInstance());
    await passWelcome(t);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('When did you become a resident?'), findsNothing);
    expect(find.textContaining('trip'), findsWidgets, reason: 'now on the travel step');
    expect(c.read(calculatorProvider).visaIso, '2022-01-01');
  });

  testWidgets('selecting another date replaces the default', (t) async {
    SharedPreferences.setMockInitialValues({});
    final c = await boot(t, await SharedPreferences.getInstance());
    await passWelcome(t);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const ValueKey('wheel-month')), const Offset(0, -56));
    await t.pumpAndSettle();
    expect(wheelsShow(t), '01 / 02 / 2022');
    expect(c.read(calculatorProvider).visaIso, '2022-02-01');
    expect(wheelsShow(t), isNot('01 / 01 / 2022'));
  });

  testWidgets('the saved date survives a restart (a new session reading the same storage)', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = await boot(t, prefs);
    await passWelcome(t);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    final again = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs), todayProvider.overrideWith(_Today.new)]);
    addTearDown(again.dispose);
    expect(again.read(calculatorProvider).visaIso, '2022-01-01');
    expect(c.read(calculatorProvider).entries.length, 1);
    expect(again.read(calculatorProvider).entries.length, 1);
  });

  testWidgets('an existing saved date is never overwritten by the default', (t) async {
    SharedPreferences.setMockInitialValues({
      'cnz.profile.v1': '{"onboarded":false,"firstName":"","email":"","noTravel":false}',
      'cnz.calculator.v1': '{"visaIso":"2021-06-15","trips":[]}',
    });
    final c = await boot(t, await SharedPreferences.getInstance());
    await passWelcome(t);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    expect(wheelsShow(t), '15 / 06 / 2021');
    expect(c.read(calculatorProvider).visaIso, '2021-06-15');
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(c.read(calculatorProvider).visaIso, '2021-06-15');
  });

  test('the default is a valid date inside the allowed range, so no validation error is raised', () {
    expect(defaultResidencyIso, '2022-01-01');
    expect(validateVisaDate(defaultResidencyIso, '2026-11-25'), isNull);
  });
}
