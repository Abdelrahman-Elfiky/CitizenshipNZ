// Flutter widget tests run with the platform set to iOS and iPhone screen sizes and safe areas. They check the shared
// Dart behaviour as iOS takes it. They do NOT compile Swift and are not a simulator or device test.
import 'package:citizenshipnz/app/nav_bar.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/primary_cta.dart';
import 'package:citizenshipnz/features/guides/widgets/guide_search_field.dart';
import 'package:citizenshipnz/features/onboarding/widgets/chapter_headline.dart';
import 'package:citizenshipnz/features/profile/services/avatar_state.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_helper.dart';

const _existing = <String, Object>{
  'cnz.profile.v1': '{"onboarded":true,"firstName":"Sam","email":"","noTravel":true}',
  'cnz.calculator.v1': '{"visaIso":"2022-01-01","trips":[]}',
};

/// name, physical size, pixel ratio, top and bottom safe areas in physical pixels.
const _phones = [('iPhone SE', Size(750, 1334), 2.0, 40.0, 0.0), ('iPhone 11', Size(828, 1792), 2.0, 96.0, 68.0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final (name, size, ratio, top, bottom) in _phones) {
    testWidgets('$name: straight into wheel-only setup, with no overflow', (t) async {
      t.view.padding = FakeViewPadding(top: top, bottom: bottom);
      t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
      await boot(t, {}, size: size, ratio: ratio);
      expect(find.text('Sign In'), findsNothing);
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      expect(find.byType(ListWheelScrollView), findsNWidgets(3));
      expect(find.byType(CupertinoDatePicker), findsNothing);
      expect(find.byType(CalendarDatePicker), findsNothing);
      expect(find.text('When did you become a resident?'), findsNothing);
      // same date step and primary button as Android, inside the safe areas
      expect(find.byType(ChapterHeadline), findsOneWidget);
      final button = t.getRect(find.byType(PrimaryCtaButton));
      expect(button.height, greaterThanOrEqualTo(PrimaryCtaButton.height));
      expect(button.bottom, lessThanOrEqualTo((size.height - bottom) / ratio));
      expect(t.takeException(), isNull);
    }, variant: ios);

    testWidgets('$name: no account buttons, nav bar above the home indicator, reset returns to setup', (t) async {
      t.view.padding = FakeViewPadding(top: top, bottom: bottom);
      t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
      final sem = t.ensureSemantics();
      final prefs = await boot(t, _existing, size: size, ratio: ratio);
      final logical = size / ratio;
      final tab = find.bySemanticsLabel(RegExp('^Profile, tab '));
      expect(t.getRect(tab).bottom, lessThanOrEqualTo(logical.height - bottom / ratio - 8));
      expect(t.getSize(find.byType(FloatingNavBar)).width, logical.width);
      await t.tap(tab);
      await t.pumpAndSettle();
      expect(find.text('Sign In'), findsNothing);
      expect(find.text('Create Account'), findsNothing);

      final reset = find.text('Reset profile and start again');
      await t.scrollUntilVisible(reset, 300, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(reset);
      await t.pumpAndSettle();
      await t.tap(reset);
      await t.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      await t.tap(find.text('Reset'));
      await t.pumpAndSettle();
      expect(find.text('Know exactly when you can apply'), findsOneWidget);
      expect(prefs.getString('cnz.calculator.v1'), isNull);
      await restart(t, prefs);
      expect(find.text('Know exactly when you can apply'), findsOneWidget);
      expect(t.takeException(), isNull);
      sem.dispose();
    }, variant: ios);
  }

  testWidgets('search suggestions are the same questions as on Android', (t) async {
    expect(guideSearchSuggestions.first, 'When can I apply for citizenship?');
    expect(guideSearchSuggestions, hasLength(10));
    expect(guideSearchSuggestions, everyElement(endsWith('?')));
  }, variant: ios);

  testWidgets('a picture saved before an app update is found again in the new folder', (t) async {
    const channel = MethodChannel('nz.citizenship/avatar');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'resolve');
      expect(call.arguments, 'avatar_7.jpg');
      return '/new/container/avatar/avatar_7.jpg';
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    SharedPreferences.setMockInitialValues({avatarStoreKey: '/old/container/avatar/avatar_7.jpg'});
    final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(await SharedPreferences.getInstance())]);
    addTearDown(c.dispose);
    expect(avatarSupported, isTrue);
    await t.runAsync(() async {
      expect(c.read(avatarProvider), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect(c.read(avatarProvider), '/new/container/avatar/avatar_7.jpg');
  }, variant: ios);
}
