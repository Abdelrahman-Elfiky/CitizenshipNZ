import 'package:citizenshipnz/core/models/content.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/accordion.dart';
import 'package:citizenshipnz/features/guides/widgets/guide_card.dart';
import 'package:citizenshipnz/features/guides/widgets/guide_search_field.dart';
import 'package:citizenshipnz/features/guides/widgets/typewriter_placeholder.dart';
import 'package:citizenshipnz/features/home/screens/learn_screen.dart';
import 'package:citizenshipnz/features/home/services/landing_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Block _p(String text) => Block(type: BlockType.p, segs: [Seg(text)]);

final _content = AppContent(
    guides: GuidesData(const [
      GuideCategory('a', 'Residency')
    ], [
      Guide(slug: 'fees', category: 'a', title: 'Fees', heading: 'Fees', desc: 'What it costs', reviewed: null, readMinutes: 2, blocks: [_p('Pay by card.')]),
    ]),
    test: const SimpleDoc('', null, []),
    updates: const [],
    faq: [
      FaqCategory('t', 'Travel', [
        FaqItem('Can I travel?', [_p('Keep your passport and card handy.')]),
        FaqItem('How long is a card payment?', [_p('Quick.')]),
      ])
    ],
    checklist: const [],
    privacy: const LegalDoc('', '', []),
    terms: const LegalDoc('', '', []),
    about: const SimpleDoc('', null, []),
    links: const [],
    bank: const QuizBank([], {}, []));

String _typed(WidgetTester t) => t
    .widget<RichText>(find.descendant(of: find.byType(TypewriterPlaceholder), matching: find.byType(RichText)))
    .text
    .toPlainText()
    .replaceAll('|', '');

void main() {
  test('guides and questions are searched together, any case, partial words', () {
    final index = LandingSearchIndex(_content);
    expect(index.guides('CAR').single.slug, 'fees');
    expect([for (final q in index.questions('CAR')) q.item.question], ['How long is a card payment?', 'Can I travel?']);
    expect(index.questions('passp').single.item.question, 'Can I travel?', reason: 'found in the answer');
    expect(index.guides('zebra'), isEmpty);
    expect(index.questions('zebra'), isEmpty);
  });

  Future<void> pump(WidgetTester t) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const LearnScreen()),
      GoRoute(path: '/guides/:slug', builder: (_, s) => Scaffold(body: Text('opened ${s.pathParameters['slug']}'))),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      overrides: [contentProvider.overrideWith((ref) async => _content)],
      child: Consumer(
          builder: (_, ref, __) => ref.watch(contentProvider).hasValue
              ? MaterialApp.router(routerConfig: router)
              : const SizedBox()),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('types and deletes one character at a time, then moves to the next suggestion', (t) async {
    await pump(t);
    final first = guideSearchSuggestions[0], second = guideSearchSuggestions[1];
    // sample every 5 ms and record each change of the text
    final seen = <String>[_typed(t)];
    var held = 0, longestHold = 0;
    for (var i = 0; i < 4000 && !(seen.last.length > 8 && second.startsWith(seen.last)); i++) {
      await t.pump(const Duration(milliseconds: 5));
      if (_typed(t) != seen.last) {
        seen.add(_typed(t));
        held = 0;
      } else if (seen.last == first) {
        longestHold = ++held > longestHold ? held : longestHold;
      }
    }
    for (var i = 1; i < seen.length; i++) {
      expect((seen[i].length - seen[i - 1].length).abs(), 1, reason: 'one character at a time');
    }
    expect(seen, containsAllInOrder([first, first.substring(0, first.length - 1), '', second.substring(0, 9)]));
    expect(longestHold * 5, greaterThan(1500), reason: 'longer pause on the full sentence');
  });

  testWidgets('focus stops it; clearing and leaving the field resumes it and restores the page', (t) async {
    await pump(t);
    expect(find.text('Explore'), findsOneWidget);
    await t.tap(find.byType(TextField));
    await t.pump();
    expect(find.byType(TypewriterPlaceholder), findsNothing);
    expect(find.text('Explore'), findsOneWidget, reason: 'focus alone changes nothing');

    await t.enterText(find.byType(TextField), 'card');
    await t.pumpAndSettle();
    expect(find.text('Explore'), findsNothing);
    expect(find.byType(GuideCard), findsOneWidget);
    expect(find.byType(Accordion), findsNWidgets(2));

    await t.tap(find.byTooltip('Clear search'));
    await t.pumpAndSettle();
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Common questions'), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    await t.pump();
    expect(find.byType(TypewriterPlaceholder), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a question opens in place, a guide opens its usual route, and nothing found can be reset', (t) async {
    await pump(t);
    await t.enterText(find.byType(TextField), 'zebra');
    await t.pumpAndSettle();
    expect(find.text('No results found'), findsOneWidget);
    await t.ensureVisible(find.text('Clear search'));
    await t.tap(find.text('Clear search'));
    await t.pumpAndSettle();
    expect(find.text('Explore'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'card');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Can I travel?'));
    await t.tap(find.text('Can I travel?'));
    await t.pumpAndSettle();
    expect(find.textContaining('passport', findRichText: true), findsOneWidget);
    await t.ensureVisible(find.byType(GuideCard));
    await t.tap(find.byType(GuideCard));
    await t.pumpAndSettle();
    expect(find.text('opened fees'), findsOneWidget);
    expect(find.byType(TypewriterPlaceholder), findsNothing);
  });
}
