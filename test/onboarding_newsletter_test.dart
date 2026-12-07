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

  await t.tap(find.text('Get started'));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.byKey(const ValueKey('wheel-day')), 80, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
  // A 2023 residency date: not yet eligible on the fixed "today", so the reminder form is shown.
  await t.drag(find.byKey(const ValueKey('wheel-year')), const Offset(0, -56));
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

  testWidgets('not yet eligible: the website reminder form, one required line without a checkbox and one unticked box', (t) async {
    final r = await toNewsletterStep(t);
    expect(find.text('Stay in the loop'), findsOneWidget);
    expect(find.bySemanticsLabel('Step 5 of 5'), findsOneWidget);
    expect(find.textContaining('Entirely optional'), findsOneWidget);
    expect(find.textContaining('Remind me about '), findsOneWidget);
    expect(find.text(reminderChoiceLabel), findsOneWidget);
    expect(find.text(atdChoiceLabel), findsOneWidget);
    expect(find.text(requiredChoiceLabel), findsNothing);
    expect(find.textContaining(reminderDataNotice), findsOneWidget);
    expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).map((c) => c.checked).toList(), [false]);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'sam@example.com');
    // a bad email is refused, with no request
    await t.enterText(find.byType(TextField), 'nope');
    await t.tap(find.text('Remind me'));
    await t.pumpAndSettle();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(r.sent, isEmpty);
    expect(r.c.read(newsletterProvider).subscribed, isFalse);
  });

  testWidgets('subscribing always sends the reminders, adds Across The Ditch when ticked, then opens the result screen', (t) async {
    final r = await toNewsletterStep(t);
    await t.ensureVisible(find.text(atdChoiceLabel));
    await t.tap(find.text(atdChoiceLabel));
    await t.pumpAndSettle();
    await t.tap(find.text('Remind me'));
    await t.pumpAndSettle();
    expect(r.sent.single['email'], 'sam@example.com');
    expect(r.sent.single['placement'], 'mobile_onboarding');
    expect(jsonDecode(r.sent.single['lists']!), ['reminder', 'eligible_email', 'citizenship_updates', 'across_the_ditch']);
    expect(find.text("You're in."), findsOneWidget);
    expect(r.c.read(newsletterProvider).subscribed, isTrue);
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('EARLIEST POTENTIAL ELIGIBILITY'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Step \d of \d')), findsNothing);
  });

  testWidgets('left unticked, Across The Ditch is not sent', (t) async {
    final r = await toNewsletterStep(t);
    await t.tap(find.text('Remind me'));
    await t.pumpAndSettle();
    expect(jsonDecode(r.sent.single['lists']!), ['reminder', 'eligible_email', 'citizenship_updates']);
    expect(r.sent.single['newsletter'], '');
  });

  testWidgets('a server refusal shows its message and does not claim success; Skip for now still works', (t) async {
    final r = await toNewsletterStep(t, reply: {'success': false, 'message': "We can't deliver to that address. Please try a different email."});
    await t.tap(find.text('Remind me'));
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
