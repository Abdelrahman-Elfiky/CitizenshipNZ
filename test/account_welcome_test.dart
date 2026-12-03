import 'package:citizenshipnz/app/app.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:citizenshipnz/features/account/services/entry_choice.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Today extends TodayNotifier {
  @override
  String build() => '2026-11-25';
}

Future<SharedPreferences> boot(WidgetTester t, Map<String, Object> initial, {Size size = const Size(1080, 2400), double ratio = 2.75}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = ratio;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  await restart(t, prefs);
  return prefs;
}

Future<void> restart(WidgetTester t, SharedPreferences prefs) async {
  await t.pumpWidget(const SizedBox());
  final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs), todayProvider.overrideWith(_Today.new)]);
  addTearDown(c.dispose);
  await t.runAsync(() => c.read(contentProvider.future));
  await t.pumpWidget(UncontrolledProviderScope(container: c, child: const CitizenshipApp()));
  await t.pump(const Duration(milliseconds: 1500));
  await t.pumpAndSettle(const Duration(milliseconds: 100));
}

Future<void> tap(WidgetTester t, String label) async {
  final button = find.widgetWithText(AppButton, label).last;
  await t.ensureVisible(button);
  await t.tap(button);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch offers the three choices; guest goes to setup and is not asked again', (t) async {
    final prefs = await boot(t, {});
    expect(find.text('Continue as Guest'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.textContaining('No account is needed'), findsOneWidget);
    await tap(t, 'Continue as Guest');
    expect(find.text('Know exactly when you can apply'), findsOneWidget);
    expect(prefs.getString(entryChoiceStoreKey), 'guest');
    await restart(t, prefs); // quit part-way through setup
    expect(find.text('Continue as Guest'), findsNothing);
    expect(find.text('Know exactly when you can apply'), findsOneWidget);
  });

  testWidgets('sign in and create account say they are unavailable; Back returns, guest escapes, nothing is stored', (t) async {
    final prefs = await boot(t, {});
    for (final label in ['Sign In', 'Create Account']) {
      await tap(t, label);
      expect(find.text('Not available yet'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Continue as Guest'), findsOneWidget);
    }
    expect(prefs.getKeys(), isEmpty, reason: 'no choice and no account saved');
    await tap(t, 'Sign In');
    await tap(t, 'Continue as a guest');
    expect(find.text('Know exactly when you can apply'), findsOneWidget);
    expect(prefs.getString(entryChoiceStoreKey), 'guest');
  });

  for (final entry in {
    'finished setup': {'cnz.profile.v1': '{"onboarded":true,"firstName":"","email":"","noTravel":true}', 'cnz.calculator.v1': '{"visaIso":"2022-01-01","trips":[]}'},
    'part-way through setup': {'cnz.calculator.v1': '{"visaIso":"2022-01-01","trips":[]}'},
  }.entries) {
    testWidgets('an existing user (${entry.key}) is not interrupted and keeps their data', (t) async {
      final prefs = await boot(t, entry.value);
      expect(find.text('Continue as Guest'), findsNothing);
      expect(prefs.getString('cnz.calculator.v1'), contains('2022-01-01'));
      expect(prefs.getString(entryChoiceStoreKey), 'guest', reason: 'a later reset is not a first launch');
    });
  }

  testWidgets('profile shows both account buttons in one row near the top, on a small phone with large text', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await boot(t, {
      'cnz.profile.v1': '{"onboarded":true,"firstName":"Alexandria","email":"","noTravel":true}',
      'cnz.calculator.v1': '{"visaIso":"2022-01-01","trips":[]}',
    }, size: const Size(640, 1280), ratio: 2);
    final sem = t.ensureSemantics();
    await t.tap(find.bySemanticsLabel(RegExp('^Profile, tab ')));
    await t.pumpAndSettle();
    final signIn = t.getRect(find.widgetWithText(AppButton, 'Sign In'));
    final create = t.getRect(find.widgetWithText(AppButton, 'Create Account'));
    expect(signIn.top, create.top);
    expect(signIn.width, closeTo(create.width, 0.5));
    expect(signIn.bottom, lessThan(640), reason: 'visible without scrolling');
    expect(signIn.top, lessThan(t.getRect(find.text('Residency')).top));
    expect(find.text('Sign out'), findsNothing);
    expect(t.takeException(), isNull);
    sem.dispose();
  });
}
