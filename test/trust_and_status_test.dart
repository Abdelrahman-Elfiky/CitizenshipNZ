import 'dart:math' as math;

import 'package:citizenshipnz/app/theme/app_colors.dart';
import 'package:citizenshipnz/core/widgets/controls.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_form.dart';
import 'package:citizenshipnz/features/onboarding/widgets/trust_boxes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_helper.dart';

void main() {
  testWidgets('three boxes in order: the counter reaching 100,000+, Since 2023, and five stars at 4.9/5', (t) async {
    await t.pumpWidget(const ProviderScope(child: MaterialApp(home: Scaffold(body: Center(child: TrustBoxes())))));
    expect(find.text('0+'), findsOneWidget);
    final before = t.getRect(find.byType(TrustBoxes));
    await t.pumpAndSettle();
    expect(t.getRect(find.byType(TrustBoxes)), before);
    expect(find.text('100,000+'), findsNWidgets(2)); // the visible figure and the hidden one that holds its space
    final x = [find.text('Processed'), find.text('Since 2023'), find.text('4.9/5')].map((f) => t.getCenter(f).dx).toList();
    expect(x[0] < x[1] && x[1] < x[2], isTrue);
    final fills = t.widgetList<RatingStar>(find.byType(RatingStar)).map((s) => s.fill).toList();
    expect(fills.take(4), everyElement(1.0));
    expect(fills.last, 0.686);
    // The fifth star is cut to leave 80% of the drawn shape filled, not of its 17px box.
    final width = 17 * math.sin(2 * math.pi / 5);
    final split = 8.5 - width / 2 + width * 0.686;
    bool clipAt(Symbol method, List<dynamic> args, double Function(Rect) edge) => method == #clipRect && (edge(args.first as Rect) - split).abs() < 0.001;
    expect(
      find.byType(RatingStar).last,
      paints
        ..something((m, args) => clipAt(m, args, (r) => r.left))
        ..path()
        ..path(style: PaintingStyle.stroke, color: AppColors.faint)
        ..something((m, args) => clipAt(m, args, (r) => r.right))
        ..path(color: AppColors.brand),
    );
    expect(find.textContaining('1,000+'), findsNothing);
    expect(find.textContaining('Tested against'), findsNothing);
  });

  for (final (name, size, scale) in [('small iPhone', Size(320, 568), 1.0), ('small Android', Size(360, 640), 1.0), ('A15', Size(360, 780), 1.0), ('large', Size(430, 932), 1.0), ('large text', Size(320, 640), 1.3)]) {
    testWidgets('the welcome screen fits without scrolling: $name', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await boot(t, {}, size: size, ratio: 1);
      expect(t.takeException(), isNull);
      expect(find.byType(Scrollable), findsNothing);
      expect(t.getRect(find.byType(TrustBoxes)).bottom, lessThanOrEqualTo(t.getRect(find.text('Get started')).top));
    });
  }

  testWidgets('already eligible: the required item has a tick and no checkbox; only Across The Ditch can be ticked', (t) async {
    final c = NewsletterFormController(placement: placementContact, eligibleNow: true);
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: NewsletterFields(controller: c)))));
    expect(t.widgetList<AppCheckbox>(find.byType(AppCheckbox)).map((b) => b.checked).toList(), [false]);
    expect(find.byWidgetPredicate((w) => w is Icon && w.icon == Icons.check_rounded && w.size == 22), findsOneWidget);
    await t.tap(find.text(requiredChoiceLabel));
    await t.pump();
    expect(c.lists, ['checklist', 'rule_alerts']);
    await t.tap(find.text(atdChoiceLabel));
    await t.pump();
    expect(c.lists, ['checklist', 'rule_alerts', 'across_the_ditch']);
  });
}
