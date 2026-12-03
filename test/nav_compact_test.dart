import 'package:citizenshipnz/app/nav_bar.dart';
import 'package:citizenshipnz/app/nav_compact.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ScrollMetrics metrics(double pixels, {double max = 2000, double min = 0}) => FixedScrollMetrics(
      minScrollExtent: min,
      maxScrollExtent: max,
      pixels: pixels,
      viewportDimension: 600,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );

void main() {
  group('NavCompactController rules', () {
    test('scrolling down past the threshold compacts; the state survives stopping', () {
      final c = NavCompactController();
      c.consume(metrics(100), 10);
      expect(c.compact, isFalse, reason: 'below the threshold nothing changes');
      c.consume(metrics(112), 10);
      c.consume(metrics(125), 10);
      expect(c.compact, isTrue);
      c.consume(metrics(125), 0); // stopped: no delta
      expect(c.compact, isTrue);
    });

    test('scrolling up past the threshold expands again', () {
      final c = NavCompactController()..consume(metrics(300), 40);
      expect(c.compact, isTrue);
      c.consume(metrics(290), -10);
      expect(c.compact, isTrue, reason: 'a small upward nudge is ignored');
      c.consume(metrics(260), -30);
      expect(c.compact, isFalse);
    });

    test('a direction change resets the run, so a wiggle never flips the bar', () {
      final c = NavCompactController();
      for (var i = 0; i < 20; i++) {
        c.consume(metrics(300), i.isEven ? 15 : -15);
      }
      expect(c.compact, isFalse);
    });

    test('near the top it is always expanded', () {
      final c = NavCompactController()..consume(metrics(300), 40);
      expect(c.compact, isTrue);
      c.consume(metrics(4), 30);
      expect(c.compact, isFalse);
    });

    test('overscroll bounce and short pages are ignored', () {
      final c = NavCompactController();
      c.consume(metrics(-30), 40); // pulling past the top
      c.consume(metrics(2050), 40); // bouncing past the bottom
      expect(c.compact, isFalse);
      c.consume(metrics(60, max: 80), 60); // content barely scrolls
      expect(c.compact, isFalse);
    });

    test('reset returns to the full-size bar and notifies once', () {
      final c = NavCompactController()..consume(metrics(300), 40);
      var n = 0;
      c.addListener(() => n++);
      c.reset();
      c.reset();
      expect(c.compact, isFalse);
      expect(n, 1);
    });
  });

  group('NavCompactController with real scrolling', () {
    Widget host(NavCompactController c, {bool nested = false}) => MaterialApp(
          home: NotificationListener<ScrollNotification>(
            onNotification: c.onScroll,
            child: ListView(children: [
              if (nested) SizedBox(height: 80, child: ListView(scrollDirection: Axis.horizontal, children: [for (var i = 0; i < 30; i++) SizedBox(width: 100, child: Text('chip $i'))])),
              for (var i = 0; i < 80; i++) SizedBox(height: 80, child: Text('row $i')),
            ]),
          ),
        );

    testWidgets('down compacts, up expands', (tester) async {
      final c = NavCompactController();
      await tester.pumpWidget(host(c));
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();
      expect(c.compact, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, 200));
      await tester.pump();
      expect(c.compact, isFalse);
    });

    testWidgets('a nested horizontal list does not change the state', (tester) async {
      final c = NavCompactController();
      await tester.pumpWidget(host(c, nested: true));
      await tester.drag(find.text('chip 1'), const Offset(-300, 0));
      await tester.pump();
      expect(c.compact, isFalse);
    });
  });

  group('FloatingNavBar (flat expanded, floating compact)', () {
    Widget bar({required bool compact, ValueChanged<int>? onSelected, int index = 0}) => MaterialApp(
          home: Scaffold(body: const SizedBox.expand(), bottomNavigationBar: FloatingNavBar(index: index, compact: compact, onSelected: onSelected ?? (_) {})),
        );
    double h(WidgetTester t) => t.getSize(find.byType(FloatingNavBar)).height;
    Finder fiveTabs() => find.bySemanticsLabel(RegExp(r', tab \d of 5'));
    const names = ['Dashboard', 'History', 'Planner', 'Guides', 'Profile'];

    testWidgets('expanded is an inset bar of five icons; compact keeps its floating pill; the height never changes', (tester) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(bar(compact: false));
      await tester.pumpAndSettle();
      expect(h(tester), FloatingNavBar.outerHeightFor(0));
      expect(FloatingNavBar.outerHeightFor(0), 64, reason: '56 bar + 8 bottom margin');
      expect(find.byType(Icon), findsNWidgets(5));
      for (final l in names) {
        expect(find.text(l), findsNothing, reason: 'icon-only, Instagram-style');
      }
      expect(fiveTabs(), findsNWidgets(5), reason: 'every destination keeps its spoken label');
      // not the full screen width: capped and centred, with space on both sides
      final screenW = tester.getSize(find.byType(Scaffold)).width;
      final left = tester.getRect(find.bySemanticsLabel('Dashboard, tab 1 of 5')).left;
      final right = tester.getRect(find.bySemanticsLabel('Profile, tab 5 of 5')).right;
      expect(left, greaterThanOrEqualTo(16));
      expect(right, lessThanOrEqualTo(screenW - 16));
      expect((left + right) / 2, closeTo(screenW / 2, 1));
      expect(right - left, lessThanOrEqualTo(440));

      await tester.pumpWidget(bar(compact: true));
      await tester.pumpAndSettle();
      expect(h(tester), FloatingNavBar.outerHeightFor(1));
      expect(FloatingNavBar.outerHeightFor(1), FloatingNavBar.outerHeightFor(0), reason: 'same space in both states: no layout jump');
      expect(FloatingNavBar.heightFor(1), 44);
      expect(find.byType(Icon), findsNWidgets(5));
      expect(fiveTabs(), findsNWidgets(5));

      await tester.pumpWidget(bar(compact: false));
      await tester.pumpAndSettle();
      expect(h(tester), FloatingNavBar.outerHeightFor(0), reason: 'expanding restores the original size');
      sem.dispose();
    });

    testWidgets('the compact pill is centred and narrower than the screen (unchanged)', (tester) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(bar(compact: true));
      await tester.pumpAndSettle();
      final first = tester.getCenter(find.bySemanticsLabel('Dashboard, tab 1 of 5'));
      final last = tester.getCenter(find.bySemanticsLabel('Profile, tab 5 of 5'));
      final screenW = tester.getSize(find.byType(Scaffold)).width;
      expect((first.dx + last.dx) / 2, closeTo(screenW / 2, 1));
      expect(last.dx - first.dx, closeTo(248 * 0.8, 1), reason: 'pill is 248 dp wide, tabs 49.6 dp apart');
      sem.dispose();
    });

    testWidgets('the transition is animated, not a jump', (tester) async {
      await tester.pumpWidget(bar(compact: false));
      await tester.pumpAndSettle();
      await tester.pumpWidget(bar(compact: true));
      await tester.pump(const Duration(milliseconds: 80));
      final mid = h(tester);
      await tester.pumpAndSettle();
      final end = h(tester);
      expect(mid, lessThan(FloatingNavBar.outerHeightFor(0) + 0.001));
      expect(mid, greaterThanOrEqualTo(end));
    });

    testWidgets('tapping works in both states', (tester) async {
      final sem = tester.ensureSemantics();
      int? picked;
      for (final compact in [false, true]) {
        await tester.pumpWidget(bar(compact: compact, onSelected: (i) => picked = i));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Planner, tab 3 of 5'));
        expect(picked, 2);
        await tester.tap(find.bySemanticsLabel('Profile, tab 5 of 5'));
        expect(picked, 4);
        picked = null;
      }
      sem.dispose();
    });

    testWidgets('touch targets are comfortable in both states', (tester) async {
      final sem = tester.ensureSemantics();
      for (final compact in [false, true]) {
        await tester.pumpWidget(bar(compact: compact));
        await tester.pumpAndSettle();
        final r = tester.getRect(find.bySemanticsLabel('Guides, tab 4 of 5'));
        expect(r.width, greaterThanOrEqualTo(44));
        expect(r.height, greaterThanOrEqualTo(44));
      }
      sem.dispose();
    });

    testWidgets('the active icon follows the selected index', (tester) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(bar(compact: false, index: 0));
      await tester.pumpAndSettle();
      final filled0 = find.byIcon(Icons.donut_large_rounded);
      expect(filled0, findsOneWidget);
      await tester.pumpWidget(bar(compact: false, index: 3));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.explore_rounded), findsOneWidget);
      expect(find.byIcon(Icons.donut_large_outlined), findsOneWidget);
      sem.dispose();
    });
  });
}
