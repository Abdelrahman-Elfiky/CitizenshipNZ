import 'dart:convert';

import 'package:citizenshipnz/app/app.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/controls.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/newsletter/services/newsletter_state.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'welcome_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Today extends TodayNotifier {
  @override
  String build() => '2026-11-25';
}

/// Takes the setup flow up to the optional email step with a fake sign-up server (nothing is ever sent for real).
Future<({ProviderContainer c, List<Map<String, String>> sent})> toNewsletterStep(WidgetTester t, {Map<String, Object> reply = const {'success': true}}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final sent = <Map<String, String>>[];
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    todayProvider.overrideWith(_Today.new),
    leadTransportProvider.overrideWithValue((u, f) async {
      sent.add(f);
      return (status: 200, body: jsonEncode(reply));
    }),
  ]);
  addTearDown(c.dispose);
  await t.runAsync(() => c.read(contentProvider.future));
  await t.pumpWidget(UncontrolledProviderScope(container: c, child: const CitizenshipApp()));
  await t.pump(const Duration(milliseconds: 1500));
  await t.pumpAndSettle(const Duration(milliseconds: 100));

  await passWelcome(t);
  await t.tap(find.text('Get started'));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.byKey(const ValueKey('wheel-day')), 80, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
  await t.drag(find.byKey(const ValueKey('wheel-day')), const Offset(0, -56));
  await t.pumpAndSettle();
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.text("I haven't travelled outside New Zealand since my residency began"), 120,
      scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
  await t.pumpAndSettle();
  await t.tap(find.text("I haven't travelled outside New Zealand since my residency began"));
  await t.pumpAndSettle();
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextField).last, 'sam@example.com');
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
  return (c: c, sent: sent);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the setup step is optional and prefilled with the profile email; the first option starts ticked and locked, the second unticked', (t) async {
    final r = await toNewsletterStep(t);
    expect(find.text('Stay in the loop'), findsOneWidget);
    expect(find.textContaining('Entirely optional'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'sam@example.com');
    expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).map((c) => c.checked).toList(), [true, false]);
    // the first cannot be unticked
    await t.ensureVisible(find.text(requiredChoiceLabel));
    await t.tap(find.text(requiredChoiceLabel));
    await t.pumpAndSettle();
    expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).first.checked, isTrue);
    // a bad email is refused, with no request
    await t.enterText(find.byType(TextField), 'nope');
    await t.tap(find.text('Subscribe'));
    await t.pumpAndSettle();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(r.sent, isEmpty);
    expect(r.c.read(newsletterProvider).subscribed, isFalse);
  });

  testWidgets('subscribing in setup always sends the first preference, adds Across The Ditch only when ticked, and completes onboarding', (t) async {
    final r = await toNewsletterStep(t);
    await t.ensureVisible(find.text(atdChoiceLabel));
    await t.tap(find.text(atdChoiceLabel));
    await t.pumpAndSettle();
    await t.tap(find.text('Subscribe'));
    await t.pumpAndSettle();
    expect(r.sent.single['email'], 'sam@example.com');
    expect(r.sent.single['placement'], 'mobile_onboarding');
    expect(jsonDecode(r.sent.single['lists']!), ['checklist', 'rule_alerts', 'across_the_ditch']);
    expect(find.text("You're in."), findsOneWidget);
    expect(r.c.read(newsletterProvider).subscribed, isTrue);
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('EARLIEST POTENTIAL ELIGIBILITY'), findsOneWidget);
  });

  testWidgets('with only the default selection, subscribing sends just checklist + rule_alerts', (t) async {
    final r = await toNewsletterStep(t);
    expect(find.text(requiredChoiceLabel), findsOneWidget);
    expect(find.text(atdChoiceLabel), findsOneWidget);
    expect(find.text('ALWAYS INCLUDED'), findsOneWidget);
    expect(find.text('OPTIONAL'), findsOneWidget);
    await t.tap(find.text('Subscribe'));
    await t.pumpAndSettle();
    expect(jsonDecode(r.sent.single['lists']!), ['checklist', 'rule_alerts']);
    expect(r.sent.single['newsletter'], '');
  });

  testWidgets('a server refusal shows its message and does not claim success; Skip for now still works', (t) async {
    final r = await toNewsletterStep(t, reply: {'success': false, 'message': "We can't deliver to that address. Please try a different email."});
    await t.tap(find.text('Subscribe'));
    await t.pumpAndSettle();
    expect(find.textContaining("can't deliver"), findsOneWidget);
    expect(find.text("You're in."), findsNothing);
    expect(r.c.read(newsletterProvider).subscribed, isFalse);
    await t.tap(find.text('Skip for now'));
    await t.pumpAndSettle();
    expect(find.text('EARLIEST POTENTIAL ELIGIBILITY'), findsOneWidget);
  });

  testWidgets('skipping sends nothing, records a decline (so the dashboard does not ask straight away) and onboarding finishes', (t) async {
    final r = await toNewsletterStep(t);
    await t.tap(find.text('Skip for now'));
    await t.pumpAndSettle();
    expect(r.sent, isEmpty);
    final n = r.c.read(newsletterProvider.notifier).refreshed();
    expect(n.subscribed, isFalse);
    expect(n.declines, 1);
    expect(n.canAutoPrompt, isFalse);
    expect(find.text('EARLIEST POTENTIAL ELIGIBILITY'), findsOneWidget);
  });
}
