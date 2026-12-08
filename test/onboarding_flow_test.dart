import 'package:citizenshipnz/app/app.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:citizenshipnz/features/calculator/services/dates.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/profile/services/profile_state.dart';
import 'package:citizenshipnz/core/widgets/cards.dart';
import 'package:flutter/material.dart';
import 'wheel_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Today extends TodayNotifier {
  @override
  String build() => todayIso();
}

Future<ProviderContainer> _container(
    SharedPreferences prefs, WidgetTester tester) async {
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    todayProvider.overrideWith(_Today.new)
  ]);
  addTearDown(c.dispose);
  // Asset loading needs real async; the splash then finds the content ready.
  await tester.runAsync(() => c.read(contentProvider.future));
  return c;
}

Future<void> _boot(WidgetTester tester, ProviderContainer c) async {
  await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const CitizenshipApp()));
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'first run: onboarding to dashboard, then persistence across a restart, then reset',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var c = await _container(prefs, tester);
    await _boot(tester, c);

    // Step 1: welcome
    expect(find.text('Know exactly when you can apply'),
        findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    // Step 2: residency. The page opens on 01 / 01 / 2022, a real saved value, so there is no empty-date error.
    expect(find.byKey(const ValueKey('wheel-day')), findsOneWidget);
    expect(find.text('When did you become a resident?'), findsNothing); // no title above the wheel
    expect(wheelsShow(tester), '01 / 01 / 2022');
    expect(c.read(calculatorProvider).visaIso, '2022-01-01');
    expect(find.text('Enter the date your resident visa was granted.'), findsNothing);
    // Rolling the day wheel one notch replaces the default (1 Jan -> 2 Jan).
    expect(find.byKey(const ValueKey('wheel-day')), findsOneWidget);
    await tester.drag(find.byKey(const ValueKey('wheel-day')), const Offset(0, -56));
    await tester.pumpAndSettle();
    expect(wheelsShow(tester), '02 / 01 / 2022');
    expect(c.read(calculatorProvider).visaIso, '2022-01-02');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 3: travel. Must either add a trip or say there was none.
    expect(find.text('Your travel history'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Add a trip, or tick the box if you have not travelled.'),
        findsOneWidget);
    await tester.tap(find.text(
        "I haven't travelled outside New Zealand since my residency began"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 4: profile. A bad email blocks Continue; skipping is allowed.
    expect(find.text('Make it yours'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Sam');
    await tester.enterText(find.byType(TextField).last, 'nope');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address, or leave it blank.'),
        findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 5: optional email updates. Nothing is ticked, nothing is sent, and Skip for now moves on.
    expect(find.text('Stay in the loop'), findsOneWidget);
    expect(find.bySemanticsLabel('Step 5 of 5'), findsOneWidget);
    expect(find.text('Subscribe'), findsOneWidget); // already eligible with a 2022 date
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    // Result screen (not a setup step): from the shared engine, with no progress bar and no estimate wording.
    expect(find.bySemanticsLabel(RegExp(r'^Step \d of \d')), findsNothing);
    expect(find.textContaining('estimate'), findsNothing);
    expect(find.text('Sam, here is your result'), findsOneWidget);
    expect(find.text('EARLIEST POTENTIAL ELIGIBILITY'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('not an official decision'), 150, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    expect(find.textContaining('not an official decision'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
    await tester.scrollUntilVisible(find.text('Go to my dashboard'), 150, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.text('Go to my dashboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to my dashboard'));
    await tester.pumpAndSettle();

    // Dashboard
    expect(find.text('Hello, Sam'), findsOneWidget);
    expect(find.text('EARLIEST POTENTIAL ELIGIBILITY'), findsOneWidget);
    expect(find.textContaining('Calculated from your dates'), findsNothing);
    expect(find.text('Open DIA presence calculator'), findsNothing);
    expect(find.text('Physical presence'), findsOneWidget);
    expect(find.byType(IndependenceNotice), findsNothing);
    expect(find.text('Plan a trip'), findsOneWidget);
    expect(find.bySemanticsLabel('Dashboard, tab 1 of 5'), findsOneWidget);
    expect(c.read(profileProvider).onboarded, isTrue);

    // Restart: same storage, new app. Lands on the dashboard, never on onboarding.
    await tester.pumpWidget(const SizedBox());
    c = await _container(prefs, tester);
    await _boot(tester, c);
    expect(find.text('Hello, Sam'), findsOneWidget);
    expect(find.text('Get started'), findsNothing);

    // Profile tab: reset returns to onboarding
    await tester.tap(find.bySemanticsLabel('Profile, tab 5 of 5'));
    await tester.pumpAndSettle();
    final reset = find.text('Reset profile and start again');
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.tap(find.text('RESET'));
    await tester.pumpAndSettle();
    expect(find.text('Know exactly when you can apply'), findsOneWidget, reason: 'reset returns to setup');
    expect(find.text('Know exactly when you can apply'),
        findsOneWidget);
    expect(c.read(profileProvider).onboarded, isFalse);
    expect(prefs.getString('cnz.profile.v1'), isNull);
  });

  testWidgets(
      'an onboarded user sees the dashboard first and can use every tab',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({
      'cnz.profile.v1':
          '{"onboarded":true,"firstName":"","email":"","noTravel":false}',
      'cnz.calculator.v1':
          '{"visaIso":"2021-06-15","trips":[{"id":"a","departure":"2023-03-01","return":"2023-03-20"},{"id":"p","departure":"${DateTime.now().year + 1}-02-01","return":"${DateTime.now().year + 1}-02-20"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    final c = await _container(prefs, tester);
    await _boot(tester, c);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Get started'), findsNothing);

    await tester.tap(find.bySemanticsLabel('History, tab 2 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Time outside New Zealand'), findsOneWidget);
    expect(find.bySemanticsLabel('Edit trip 1'), findsOneWidget);
    expect(find.text('Add a trip'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Planner, tab 3 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Plan before you book'), findsOneWidget);
    expect(find.text('Plan a future trip'), findsOneWidget);
    expect(find.textContaining('This trip alone'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Guides, tab 4 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Explore'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Profile, tab 5 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('First name'), findsOneWidget);
  });

  testWidgets(
      'small phone with large text: no overflow on any tab or onboarding step',
      (tester) async {
    tester.view.physicalSize = const Size(640, 1280); // 320 x 640 dp
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
    SharedPreferences.setMockInitialValues({
      'cnz.profile.v1':
          '{"onboarded":true,"firstName":"Alexandria","email":"","noTravel":false}',
      'cnz.calculator.v1':
          '{"visaIso":"2021-06-15","trips":[{"id":"a","departure":"2023-03-01","return":"2023-03-20"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    final c = await _container(prefs, tester);
    await _boot(tester, c);

    for (final tab in [
      'Dashboard',
      'History',
      'Planner',
      'Guides',
      'Profile'
    ]) {
      await tester.tap(find.bySemanticsLabel(RegExp('^$tab, tab ')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overflow on $tab');
    }

    // Onboarding steps on the same small screen
    c.read(profileProvider.notifier).resetAll();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'overflow on the account welcome');
    expect(find.text('Get started'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'overflow on welcome');
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'overflow on residency');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('wheel-day')), 80, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('wheel-day')), const Offset(0, -56));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'overflow on travel');
    await tester.scrollUntilVisible(find.text("I haven't travelled outside New Zealand since my residency began"), 120, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(
        "I haven't travelled outside New Zealand since my residency began"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'overflow on profile step');
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'overflow on newsletter step');
    expect(find.text('Stay in the loop'), findsOneWidget);
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Go to my dashboard'), 150, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    expect(find.text('Go to my dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'overflow on results');
  });

  testWidgets('name field: tap, type with the keyboard open on a small phone, text survives back and forward', (tester) async {
    tester.view.physicalSize = const Size(640, 1280); // 320 x 640 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(() {
      tester.view.reset();
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = await _container(prefs, tester);
    await _boot(tester, c);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('wheel-day')), 80, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byKey(const ValueKey('wheel-day')), const Offset(0, -56));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text("I haven't travelled outside New Zealand since my residency began"), 120, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    await tester.tap(find.text("I haven't travelled outside New Zealand since my residency began"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Make it yours'), findsOneWidget);

    final field = find.byType(TextField).first;
    await tester.tap(field);
    await tester.pumpAndSettle();
    // the keyboard opens after the tap and shrinks the viewport
    tester.view.viewInsets = const FakeViewPadding(bottom: 560);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsWidgets, reason: 'the field must still exist once the keyboard is open');
    await tester.enterText(field, 'Sam');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'Sam');
    final r = tester.getRect(field);
    expect(r.top, greaterThanOrEqualTo(0), reason: 'name field must stay on screen above the keyboard');
    expect(r.bottom, lessThanOrEqualTo(640 - 280), reason: 'name field must not sit under the keyboard');
    expect(r.bottom, lessThanOrEqualTo(tester.getRect(find.text('Continue')).top), reason: 'footer must not cover the field');

    // back and forward keeps the name
    tester.view.resetViewInsets();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, 'Sam');
  });

  testWidgets('travel step: a clear Add trip action, first and further trips, and a Skip for no travel', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = await _container(prefs, tester);
    await _boot(tester, c);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('wheel-day')), const Offset(0, -56));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // empty state explains what to do, with Add and Skip both available
    expect(find.text('Add your first trip'), findsOneWidget);
    expect(find.text('No trips added yet'), findsOneWidget);
    expect(find.text('Skip, I have not travelled'), findsOneWidget);

    // Add a first trip: the entry screen opens, both dates can be chosen and it saves back to the step
    await tester.tap(find.text('Add your first trip'));
    await tester.pumpAndSettle();
    expect(find.text('Add trip'), findsWidgets);
    final days = find.byKey(const ValueKey('wheel-day'));
    await tester.drag(days.at(0), const Offset(0, -46));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('RETURNED'), 120, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.drag(days.at(1), const Offset(0, -46 * 3));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'Add trip'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Edit trip 1'), findsOneWidget);
    expect(find.text('No trips added yet'), findsNothing);
    expect(find.text('Skip, I have not travelled'), findsNothing);

    // more trips can be added
    expect(find.text('Add another trip'), findsOneWidget);
    expect(c.read(calculatorProvider).trips.length, 1);
  });

  testWidgets('the real shell: bar goes compact on scroll down, expands on scroll up, and every tab still works', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'cnz.profile.v1': '{"onboarded":true,"firstName":"","email":"","noTravel":false}',
      'cnz.calculator.v1': '{"visaIso":"2021-06-15","trips":[{"id":"a","departure":"2023-03-01","return":"2023-03-20"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    final c = await _container(prefs, tester);
    await _boot(tester, c);

    double barHeight() => tester.getCenter(find.bySemanticsLabel('Profile, tab 5 of 5')).dx - tester.getCenter(find.bySemanticsLabel('Dashboard, tab 1 of 5')).dx; // tab spread: wide when expanded, narrow in the pill
    final full = barHeight();

    // Dashboard: scroll down -> compact (never hidden), scroll up -> back to the exact original height
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    final small = barHeight();
    expect(small, lessThan(full));
    expect(small, greaterThan(150));
    expect(find.bySemanticsLabel(RegExp(r', tab \d of 5')), findsNWidgets(5), reason: 'all five destinations stay available in the icon-only pill');
    await tester.drag(find.byType(ListView).first, const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(barHeight(), full);

    // compact again, then tap each destination: it navigates and the bar returns to full size
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(barHeight(), lessThan(full));
    await tester.tap(find.bySemanticsLabel('History, tab 2 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Time outside New Zealand'), findsOneWidget);
    expect(barHeight(), full);
    await tester.tap(find.bySemanticsLabel('Planner, tab 3 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Plan before you book'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Guides, tab 4 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Explore'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Profile, tab 5 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('First name'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Dashboard, tab 1 of 5'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
