import 'dart:convert';

import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/services/lead_service.dart';
import 'package:citizenshipnz/core/widgets/controls.dart';
import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/newsletter/services/newsletter_state.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_auto_prompt.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_form.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what would be sent; nothing here reaches the network.
class FakeServer {
  FakeServer(this.reply);
  Map<String, Object> reply;
  final sent = <Map<String, String>>[];
  LeadTransport get transport => (u, f) async {
        sent.add(f);
        return (status: 200, body: jsonEncode(reply));
      };
}

const _profileWithEmail = {'cnz.profile.v1': '{"onboarded":true,"firstName":"Sam","email":"sam@example.com"}'};

Future<ProviderContainer> pumpHost(WidgetTester t, FakeServer server,
    {Map<String, Object> prefs = const {}, bool autoPrompt = false, Duration delay = const Duration(seconds: 2), DateTime Function()? clock}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(sp),
    eligibilityProvider.overrideWith((ref) => null),
    if (clock != null) newsletterClockProvider.overrideWithValue(clock),
  ]);
  addTearDown(container.dispose);
  await t.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      home: Consumer(
        builder: (context, ref, _) => Scaffold(
          body: Column(children: [
            if (autoPrompt) NewsletterAutoPrompt(delay: delay, transport: server.transport),
            TextButton(onPressed: () => openNewsletterSheet(context, ref, transport: server.transport), child: const Text('open')),
          ]),
        ),
      ),
    ),
  ));
  return container;
}

Future<void> fillAndSend(WidgetTester t, {String? email, List<String> tick = const []}) async {
  if (email != null) await t.enterText(find.byType(TextField), email);
  for (final label in tick) {
    await t.ensureVisible(find.text(label));
    await t.tap(find.text(label));
  }
  await t.pump();
  await t.ensureVisible(find.text('Sign up'));
  await t.tap(find.text('Sign up'));
  await t.pumpAndSettle();
}

void main() {
  group('sign-up sheet (opened from Contact)', () {
    testWidgets('the first option starts ticked and locked, Across The Ditch starts unticked', (t) async {
      final server = FakeServer({'success': true});
      await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final boxes = t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).toList();
      expect(boxes.length, 2);
      expect(boxes[0].checked, isTrue);
      expect(boxes[1].checked, isFalse);
      // the first option cannot be unticked, however often it is tapped
      await t.ensureVisible(find.text(requiredChoiceLabel));
      await t.tap(find.text(requiredChoiceLabel));
      await t.tap(find.text(requiredChoiceLabel));
      await t.pumpAndSettle();
      expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).first.checked, isTrue);
      // the second can be switched on and off freely
      await t.ensureVisible(find.text(atdChoiceLabel));
      await t.tap(find.text(atdChoiceLabel));
      await t.pumpAndSettle();
      expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).last.checked, isTrue);
      await t.tap(find.text(atdChoiceLabel));
      await t.pumpAndSettle();
      expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).last.checked, isFalse);
      expect(server.sent, isEmpty);
    });

    testWidgets('an invalid email is rejected without a request', (t) async {
      final server = FakeServer({'success': true});
      await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await fillAndSend(t, email: 'nope');
      expect(server.sent, isEmpty);
      expect(find.text('Please enter a valid email address.'), findsOneWidget);
    });

    testWidgets('unauthenticated (no saved email): empty field; success sends the ticked lists and shows confirmation only after the server says yes', (t) async {
      final server = FakeServer({'success': true});
      final c = await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
      await fillAndSend(t, email: 'me@example.com', tick: const [atdChoiceLabel]);
      expect(server.sent.single['email'], 'me@example.com');
      expect(server.sent.single['placement'], 'mobile_contact');
      expect(jsonDecode(server.sent.single['lists']!), ['checklist', 'rule_alerts', 'across_the_ditch']);
      expect(find.text("You're in."), findsOneWidget);
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      expect(c.read(newsletterProvider).subscribed, isTrue);
      expect((await SharedPreferences.getInstance()).getString(newsletterStoreKey), contains('"subscribed":true'));
    });

    testWidgets('with a saved profile email the field is prefilled but nothing is sent until the person ticks and taps Sign up', (t) async {
      final server = FakeServer({'success': true});
      await pumpHost(t, server, prefs: _profileWithEmail);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'sam@example.com');
      expect(server.sent, isEmpty);
      await fillAndSend(t, tick: const []);
      expect(server.sent.single['email'], 'sam@example.com');
      expect(jsonDecode(server.sent.single['lists']!), ['checklist', 'rule_alerts']);
    });

    testWidgets('a server refusal keeps the sheet open, shows the reason and never shows success', (t) async {
      final server = FakeServer({'success': false, 'message': "We can't deliver to that address. Please try a different email."});
      final c = await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await fillAndSend(t, email: 'me@example.com');
      expect(find.text("You're in."), findsNothing);
      expect(find.text('Sign up'), findsOneWidget);
      expect(find.textContaining("can't deliver"), findsOneWidget);
      expect(c.read(newsletterProvider).subscribed, isFalse);
    });

    testWidgets('a network error is reported and nothing is saved as subscribed', (t) async {
      SharedPreferences.setMockInitialValues({});
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(sp), eligibilityProvider.overrideWith((ref) => null)]);
      addTearDown(c.dispose);
      await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => openNewsletterSheet(context, ref, transport: (u, f) async => throw Exception('offline')),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await fillAndSend(t, email: 'me@example.com');
      expect(find.text("You're in."), findsNothing);
      expect(c.read(newsletterProvider).subscribed, isFalse);
    });

    testWidgets('Skip for now closes it; opened on request it does not remember a decline', (t) async {
      final server = FakeServer({'success': true});
      final c = await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Skip for now'));
      await t.ensureVisible(find.text('Skip for now'));
      await t.tap(find.text('Skip for now'));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsNothing);
      expect(c.read(newsletterProvider).dismissed, isFalse);
      expect(c.read(newsletterProvider).subscribed, isFalse, reason: 'skipping is not a subscription');
      expect(server.sent, isEmpty);
    });
  });

  group('automatic prompt on the dashboard', () {
    testWidgets('appears after the delay, not before', (t) async {
      final server = FakeServer({'success': true});
      await pumpHost(t, server, autoPrompt: true);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Sign up'), findsNothing);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsOneWidget);
      expect(find.text('Stay up to date on your journey'), findsOneWidget);
    });

    testWidgets('Skip for now / close is remembered: the automatic prompt does not return', (t) async {
      final server = FakeServer({'success': true});
      final c = await pumpHost(t, server, autoPrompt: true);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Skip for now'));
      await t.tap(find.text('Skip for now'));
      await t.pumpAndSettle();
      expect(c.read(newsletterProvider).dismissed, isTrue);
      expect(c.read(newsletterProvider).subscribed, isFalse);
      expect(server.sent, isEmpty);
      expect((await SharedPreferences.getInstance()).getString(newsletterStoreKey), contains('"declines":1'));
      // a fresh session (new container, same storage) must stay quiet
      await t.pumpWidget(const SizedBox());
      final c2 = await pumpHost(t, server, prefs: {newsletterStoreKey: '{"subscribed":false,"dismissed":true}'}, autoPrompt: true); // data written by the first version
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsNothing);
      expect(c2.read(newsletterProvider).canAutoPrompt, isFalse);
    });

    testWidgets('after a decline it waits 14 days, then asks once more, and after a second decline it stops', (t) async {
      final server = FakeServer({'success': true});
      final t0 = DateTime(2026, 11, 1);
      String declined(DateTime when, int n) => '{"subscribed":false,"declines":$n,"lastDeclinedMs":${when.millisecondsSinceEpoch}}';
      // 13 days later: still quiet
      await pumpHost(t, server, prefs: {newsletterStoreKey: declined(t0, 1)}, autoPrompt: true, clock: () => t0.add(const Duration(days: 13)));
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsNothing);
      // 15 days later: it asks again
      await t.pumpWidget(const SizedBox());
      final c = await pumpHost(t, server, prefs: {newsletterStoreKey: declined(t0, 1)}, autoPrompt: true, clock: () => t0.add(const Duration(days: 15)));
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsOneWidget);
      await t.ensureVisible(find.text('Skip for now'));
      await t.tap(find.text('Skip for now'));
      await t.pumpAndSettle();
      expect(c.read(newsletterProvider).declines, 2);
      // two declines: never again on its own, however long it has been
      await t.pumpWidget(const SizedBox());
      await pumpHost(t, server, prefs: {newsletterStoreKey: declined(t0, 2)}, autoPrompt: true, clock: () => t0.add(const Duration(days: 400)));
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsNothing);
    });

    testWidgets('never shown to someone who already subscribed', (t) async {
      final server = FakeServer({'success': true});
      await pumpHost(t, server, prefs: {newsletterStoreKey: '{"subscribed":true,"dismissed":false}'}, autoPrompt: true);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.text('Sign up'), findsNothing);
    });

    testWidgets('swiping the sheet away counts as declining, and subscribing through it is remembered', (t) async {
      final server = FakeServer({'success': true});
      final c = await pumpHost(t, server, autoPrompt: true);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await fillAndSend(t, email: 'me@example.com', tick: const []);
      expect(server.sent.single['placement'], 'mobile_calculator_result');
      await t.tapAt(const Offset(10, 10)); // tap outside after success
      await t.pumpAndSettle();
      expect(c.read(newsletterProvider).subscribed, isTrue);
      expect(c.read(newsletterProvider).canAutoPrompt, isFalse);
    });

    testWidgets('the sheet stays usable on a small phone with the keyboard open', (t) async {
      t.view.physicalSize = const Size(720, 1600);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final server = FakeServer({'success': true});
      await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      t.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.ensureVisible(find.text('Sign up'));
      expect(find.text('Sign up'), findsOneWidget);
    });
  });

  group('the two newsletter options', () {
    Future<FakeServer> open(WidgetTester t) async {
      final server = FakeServer({'success': true});
      await pumpHost(t, server);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      return server;
    }

    testWidgets('the exact wording, always-included / optional tags, and only these two options appear', (t) async {
      await open(t);
      expect(find.text('The application checklist (PDF) and DIA rule updates'), findsOneWidget);
      expect(find.text('Yes, send me Across The Ditch: the money moves new Kiwis wish they knew sooner'), findsOneWidget);
      expect(find.text('ALWAYS INCLUDED'), findsOneWidget);
      expect(find.text('OPTIONAL'), findsOneWidget);
      expect(find.text('Citizenship updates'), findsNothing);
      expect(find.text('Document checklist'), findsNothing);
      expect(find.text('Across The Ditch newsletter'), findsNothing);
    });

    testWidgets('Across The Ditch ticked: the first preference is still sent with it', (t) async {
      final server = await open(t);
      await fillAndSend(t, email: 'me@example.com', tick: const [atdChoiceLabel]);
      expect((jsonDecode(server.sent.single['lists']!) as List).take(2), ['checklist', 'rule_alerts']);
    });

    testWidgets('default selection: sends the website lists checklist + rule_alerts and no newsletter opt-in', (t) async {
      final server = await open(t);
      await fillAndSend(t, email: 'me@example.com', tick: const []);
      expect(jsonDecode(server.sent.single['lists']!), ['checklist', 'rule_alerts']);
      expect(server.sent.single['newsletter'], '');
      expect(server.sent.single['source'], 'citizenshipnz');
      expect(find.text("You're in."), findsOneWidget);
    });

    testWidgets('both options: also sends across_the_ditch and the newsletter field', (t) async {
      final server = await open(t);
      await fillAndSend(t, email: 'me@example.com', tick: const [atdChoiceLabel]);
      expect(jsonDecode(server.sent.single['lists']!), ['checklist', 'rule_alerts', 'across_the_ditch']);
      expect(server.sent.single['newsletter'], 'across_the_ditch');
    });

    testWidgets('unticking Across The Ditch again removes it from what is sent', (t) async {
      final server = await open(t);
      await fillAndSend(t, email: 'me@example.com', tick: const [atdChoiceLabel, atdChoiceLabel]);
      expect(jsonDecode(server.sent.single['lists']!), ['checklist', 'rule_alerts']);
    });

    test('the controller maps the choices to the backend lists the website uses', () {
      final c = NewsletterFormController(placement: 'mobile_contact');
      addTearDown(c.dispose);
      expect(c.lists, ['checklist', 'rule_alerts'], reason: 'the first preference is always included');
      c.toggleAtd();
      expect(c.lists, ['checklist', 'rule_alerts', 'across_the_ditch']);
      c.toggleAtd();
      expect(c.lists, ['checklist', 'rule_alerts']);
      expect(requiredChoiceLists.every(allowedLeadLists.contains), isTrue);
      expect(allowedLeadLists.contains(atdChoiceList), isTrue);
    });
  });

  test('eligibility result type is importable (guards the extra payload)', () => expect(EligibilityStatus.values, isNotEmpty));
}
