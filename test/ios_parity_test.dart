// Flutter widget tests run with the platform set to iOS and iPhone screen sizes and safe areas. They check the shared
// Dart behaviour as iOS takes it. They do NOT compile Swift and are not a simulator or device test.
import 'package:citizenshipnz/app/nav_bar.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:citizenshipnz/features/profile/services/avatar_state.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_welcome_test.dart' show boot, restart, tap;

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
    testWidgets('$name: welcome, guest, wheel-only setup, with no overflow', (t) async {
      t.view.padding = FakeViewPadding(top: top, bottom: bottom);
      t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
      await boot(t, {}, size: size, ratio: ratio);
      for (final label in ['Continue as Guest', 'Sign In', 'Create Account']) {
        expect(find.text(label), findsOneWidget);
      }
      await tap(t, 'Continue as Guest');
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      expect(find.byType(ListWheelScrollView), findsNWidgets(3));
      expect(find.byType(CupertinoDatePicker), findsNothing);
      expect(find.byType(CalendarDatePicker), findsNothing);
      expect(find.text('When did you become a resident?'), findsNothing);
      expect(t.takeException(), isNull);
    }, variant: ios);

    testWidgets('$name: profile buttons in one row, nav bar above the home indicator, reset returns to welcome', (t) async {
      t.view.padding = FakeViewPadding(top: top, bottom: bottom);
      t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
      final sem = t.ensureSemantics();
      final prefs = await boot(t, _existing, size: size, ratio: ratio);
      expect(find.text('Continue as Guest'), findsNothing, reason: 'existing users are not interrupted');
      final logical = size / ratio;
      final tab = find.bySemanticsLabel(RegExp('^Profile, tab '));
      expect(t.getRect(tab).bottom, lessThanOrEqualTo(logical.height - bottom / ratio - 8));
      expect(t.getSize(find.byType(FloatingNavBar)).width, logical.width);
      await t.tap(tab);
      await t.pumpAndSettle();
      final a = t.getRect(find.widgetWithText(AppButton, 'Sign In'));
      final b = t.getRect(find.widgetWithText(AppButton, 'Create Account'));
      expect(a.top, b.top);
      expect(a.width, closeTo(b.width, 0.5));
      expect(a.bottom, lessThan(logical.height));

      final reset = find.text('Reset profile and start again');
      await t.scrollUntilVisible(reset, 300, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(reset);
      await t.pumpAndSettle();
      await t.tap(reset);
      await t.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      await t.tap(find.text('Reset'));
      await t.pumpAndSettle();
      expect(find.text('Continue as Guest'), findsOneWidget);
      expect(prefs.getString('cnz.calculator.v1'), isNull);
      await restart(t, prefs);
      expect(find.text('Continue as Guest'), findsOneWidget);
      expect(t.takeException(), isNull);
      sem.dispose();
    }, variant: ios);
  }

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
