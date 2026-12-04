import 'package:citizenshipnz/core/models/content.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/features/guides/screens/guides_screen.dart';
import 'package:citizenshipnz/features/guides/services/guide_search.dart';
import 'package:citizenshipnz/features/guides/widgets/guide_card.dart';
import 'package:citizenshipnz/features/guides/widgets/guide_search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Guide _guide(String slug, String category, String title, String body) => Guide(
    slug: slug,
    category: category,
    title: title,
    heading: title,
    desc: '',
    reviewed: null,
    readMinutes: 3,
    blocks: [
      Block(type: BlockType.callout, title: 'Note', blocks: [
        Block(type: BlockType.p, segs: [Seg(body)])
      ])
    ]);

final _data = GuidesData(const [
  GuideCategory('a', 'Residency'),
  GuideCategory('b', 'Applying')
], [
  _guide('one', 'a', 'Presence rules', 'You can mention a Passport here.'),
  _guide('two', 'b', 'Passport photos', 'Use a plain background.'),
]);

void main() {
  test('searches all text, ignoring case, with partial words; title matches come first', () {
    final index = GuideSearchIndex(_data);
    List<String> find(String q, [String? c]) => [for (final g in index.search(q, category: c)) g.slug];
    expect(find(''), ['one', 'two']);
    expect(find('PASSPO'), ['two', 'one']);
    expect(find('plain backgr'), ['two']);
    expect(find('residen'), ['one'], reason: 'category name');
    expect(find('passport', 'a'), ['one']);
    expect(find('zebra'), isEmpty);
  });

  Future<void> pumpScreen(WidgetTester t) async {
    final content = AppContent(
        guides: _data,
        test: const SimpleDoc('', null, []),
        updates: const [],
        faq: const [],
        checklist: const [],
        privacy: const LegalDoc('', '', []),
        terms: const LegalDoc('', '', []),
        about: const SimpleDoc('', null, []),
        links: const [],
        bank: const QuizBank([], {}, []));
    await t.pumpWidget(ProviderScope(
      overrides: [contentProvider.overrideWith((ref) async => content)],
      child: Consumer(
          builder: (_, ref, __) =>
              MaterialApp(home: ref.watch(contentProvider).hasValue ? const GuidesScreen() : const SizedBox())),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('suggestions rotate only while the field is empty and unfocused', (t) async {
    await pumpScreen(t);
    expect(find.text(guideSearchSuggestions[0]), findsOneWidget);
    await t.pump(GuideSearchField.interval);
    await t.pumpAndSettle();
    expect(find.text(guideSearchSuggestions[1]), findsOneWidget);

    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    expect(find.text(guideSearchSuggestions[1]), findsNothing);
    expect(find.text(guideSearchHint), findsOneWidget);
    await t.enterText(find.byType(TextField), 'photo');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(GuideSearchField.interval);
    await t.pumpAndSettle();
    for (final s in guideSearchSuggestions) {
      expect(find.text(s), findsNothing);
    }
  });

  testWidgets('results update as you type; both ways of clearing restore the full list', (t) async {
    await pumpScreen(t);
    await t.enterText(find.byType(TextField), 'photo');
    await t.pumpAndSettle();
    expect(find.byType(GuideCard), findsOneWidget);
    await t.tap(find.byTooltip('Clear search'));
    await t.pumpAndSettle();
    expect(find.byType(GuideCard), findsNWidgets(2));

    await t.enterText(find.byType(TextField), 'zebra');
    await t.pumpAndSettle();
    expect(find.text('No guides found'), findsOneWidget);
    await t.ensureVisible(find.text('Clear search'));
    await t.tap(find.text('Clear search'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(find.byType(GuideCard), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('reduced motion shows a still placeholder', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpScreen(t);
    expect(find.text(guideSearchHint), findsOneWidget);
    expect(find.text(guideSearchSuggestions[0]), findsNothing);
  });
}
