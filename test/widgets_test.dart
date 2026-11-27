import 'package:citizenshipnz/app/theme/app_theme.dart';
import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:citizenshipnz/core/widgets/pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'a footer button keeps its natural height (regression: it once filled the screen)',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: StackPage(
          title: 'T',
          footer: AppButton(label: 'Add trip', onPressed: () {}),
          children: const [Text('body')]),
    ));
    final size =
        tester.getSize(find.widgetWithText(Container, 'Add trip').first);
    expect(size.height, lessThan(80));
    expect(find.text('body'), findsOneWidget);
  });

  testWidgets('disabled buttons do not fire and enabled ones do',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: Column(children: [
        AppButton(label: 'On', onPressed: () => taps++),
        const AppButton(label: 'Off', onPressed: null),
      ])),
    ));
    await tester.tap(find.text('On'));
    await tester.tap(find.text('Off'));
    expect(taps, 1);
  });
}
