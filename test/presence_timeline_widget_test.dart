import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/dashboard/widgets/presence_timeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pump(WidgetTester t, EligibilityResult r) async {
  t.view.physicalSize = const Size(1080, 4000);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: PresenceTimelineCard(result: r)))));
}

void main() {
  testWidgets('not yet eligible: oldest block first, the website wording, and a Today / On your date switch', (t) async {
    final r = findEarliestDate('2024-09-15', const [], '2026-06-01');
    await pump(t, r);
    expect(find.text('Your five-year presence timeline'), findsOneWidget);
    expect(find.textContaining('days in NZ by your date (1,350 needed)'), findsOneWidget);
    expect(find.text('On your date'), findsOneWidget);
    expect(find.textContaining('Still needed'), findsNWidgets(5));
    expect(find.textContaining('Each block runs from'), findsOneWidget);

    await t.tap(find.text('Today'));
    await t.pumpAndSettle();
    expect(find.textContaining('This is where you stand today'), findsOneWidget);
    // today the oldest blocks pre-date the residency start, and they are listed first (the newest block is last)
    expect(find.text('NOT RESIDENT YET'), findsNWidgets(3));
    expect(t.getTopLeft(find.text('NOT RESIDENT YET').first).dy, lessThan(t.getTopLeft(find.textContaining('Still needed:').last).dy));
    expect(t.getTopLeft(find.text('NOT RESIDENT YET').last).dy, lessThan(t.getTopLeft(find.textContaining('Still needed:').last).dy));
    expect(find.textContaining('by your date'), findsNothing);
  });

  testWidgets('eligible now: no switch, counted back from today', (t) async {
    final r = findEarliestDate('2015-01-01', const [], '2026-06-01');
    await pump(t, r);
    expect(r.status, EligibilityStatus.eligibleNow);
    expect(find.text('On your date'), findsNothing);
    expect(find.textContaining('counted back from today'), findsOneWidget);
    expect(find.text('MET'), findsNWidgets(5));
    expect(find.textContaining('You meet the 1,350 day total'), findsOneWidget);
  });
}
