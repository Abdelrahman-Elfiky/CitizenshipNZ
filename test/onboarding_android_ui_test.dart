import 'package:citizenshipnz/features/guides/widgets/guide_search_field.dart';
import 'package:citizenshipnz/core/widgets/primary_cta.dart';
import 'package:citizenshipnz/features/onboarding/widgets/chapter_headline.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every search question fits a narrow phone', () {
    expect(guideSearchSuggestions.toSet().length, guideSearchSuggestions.length);
    for (final q in guideSearchSuggestions) {
      expect(q, endsWith('?'));
      expect(q.length, lessThanOrEqualTo(34), reason: q);
    }
  });

  for (final (size, ratio) in [(const Size(640, 1280), 2.0), (const Size(1080, 2340), 2.625), (const Size(720, 1520), 2.0)]) {
    testWidgets('date step on $size: headline over the wheel, one progress bar, Back and Continue work', (t) async {
      final prefs = await boot(t, {}, size: size, ratio: ratio);
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      final wheel = t.getRect(find.byKey(const ValueKey('wheel-day')));
      final panel = t.getRect(find.byType(ChapterHeadline));
      expect(panel.bottom, lessThan(wheel.top));
      expect(panel.height, greaterThanOrEqualTo(ChapterHeadline.minHeight));
      expect(panel.top, lessThan(90), reason: 'starts right under the progress bar');
      expect(wheel.top - panel.bottom, lessThan(40), reason: 'no empty band');
      expect(find.textContaining('2022'), findsOneWidget, reason: 'the date is not repeated');
      final button = t.getRect(find.byType(PrimaryCtaButton));
      if (defaultTargetPlatform == TargetPlatform.android) expect(button.height, greaterThanOrEqualTo(58));
      expect(button.bottom, lessThanOrEqualTo(size.height / ratio));
      expect(prefs.getString('cnz.calculator.v1'), contains('2022-01-01'));
      expect(find.bySemanticsLabel('Step 2 of 5'), findsOneWidget, reason: 'exactly one progress indicator');
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(find.text('Get started'), findsOneWidget);
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('wheel-day')), findsNothing);
      expect(find.bySemanticsLabel('Step 3 of 5'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  }
}
