import 'package:citizenshipnz/core/widgets/primary_cta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));
  double scale(WidgetTester t) => t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

  testWidgets('settles while pressed and taps once', (t) async {
    var taps = 0;
    await t.pumpWidget(host(PrimaryCtaButton(label: 'Continue', onPressed: () => taps++)));
    expect(t.getSize(find.byType(PrimaryCtaButton)).height, PrimaryCtaButton.height);
    final press = await t.startGesture(t.getCenter(find.text('Continue')));
    await t.pump(const Duration(milliseconds: 150));
    expect(scale(t), lessThan(1));
    await press.up();
    await t.pumpAndSettle();
    expect(scale(t), 1);
    expect(taps, 1);
  });

  testWidgets('disabled and loading do not react', (t) async {
    var taps = 0;
    await t.pumpWidget(host(const PrimaryCtaButton(label: 'Continue', onPressed: null)));
    await t.tap(find.text('Continue'));
    expect(t.widget<Opacity>(find.byType(Opacity).first).opacity, lessThan(1));
    await t.pumpWidget(host(PrimaryCtaButton(label: 'Continue', loading: true, onPressed: () => taps++)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.tap(find.byType(PrimaryCtaButton));
    expect(taps, 0);
  });
}
