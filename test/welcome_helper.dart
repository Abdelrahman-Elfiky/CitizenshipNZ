import 'package:flutter_test/flutter_test.dart';

/// On a first launch, chooses guest mode so a test reaches setup. Does nothing if the welcome screen is not showing.
Future<void> passWelcome(WidgetTester t) async {
  final guest = find.text('Continue as Guest');
  if (guest.evaluate().isEmpty) return;
  await t.ensureVisible(guest);
  await t.tap(guest);
  await t.pumpAndSettle();
}
