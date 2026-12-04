// Starts the whole app on a test device.
import 'package:citizenshipnz/app/app.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/buttons.dart';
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
