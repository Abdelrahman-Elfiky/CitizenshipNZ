import 'dart:convert';

import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/profile/widgets/entries_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Today extends TodayNotifier {
  @override
  String build() => '2026-11-25';
}

Future<ProviderContainer> make(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs), todayProvider.overrideWith(_Today.new)]);
  addTearDown(c.dispose);
  return c;
}

const legacy = {
  'cnz.calculator.v1': '{"visaIso":"2021-06-15","trips":[{"id":"a","departure":"2023-03-01","return":"2023-03-20"}]}',
};

Trip trip(String id, String d, String r) => Trip(id: id, departure: d, returned: r);

void main() {
  group('migration and persistence', () {
    test('an existing single residency date and its trips become exactly one selected entry; nothing is deleted', () async {
      final c = await make(legacy);
      final s = c.read(calculatorProvider);
      expect(s.entries.length, 1);
      expect(s.visaIso, '2021-06-15');
      expect(s.trips.single.id, 'a');
      expect(s.selected!.id, s.selectedId);
      expect((await SharedPreferences.getInstance()).getString('cnz.calculator.v1'), isNotNull, reason: 'the original key is kept');
    });

    test('a person who never set anything has no entries; the first date creates the first entry', () async {
      final c = await make({});
      expect(c.read(calculatorProvider).entries, isEmpty);
      expect(c.read(eligibilityProvider), isNull);
      c.read(calculatorProvider.notifier).setVisa('2021-06-15');
      expect(c.read(calculatorProvider).entries.length, 1);
      expect(c.read(eligibilityProvider), isNotNull);
    });

    test('entries, trips and the selection survive a restart; the original key mirrors the selected entry', () async {
      final c1 = await make(legacy);
      final n = c1.read(calculatorProvider.notifier);
      final second = n.addEntry('2024-03-10')!;
      n.upsertTrip(trip('b', '2025-01-05', '2025-01-20'));
      final prefs = await SharedPreferences.getInstance();

      final c2 = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs), todayProvider.overrideWith(_Today.new)]);
      addTearDown(c2.dispose);
      final s = c2.read(calculatorProvider);
      expect(s.entries.length, 2);
      expect(s.selectedId, second);
      expect(s.visaIso, '2024-03-10');
      expect(s.trips.single.id, 'b');
      expect(s.entries.first.trips.single.id, 'a');
      expect(jsonDecode(prefs.getString('cnz.calculator.v1')!)['visaIso'], '2024-03-10');
    });

    test('an unreadable entries record falls back to the original single-entry data', () async {
      final c = await make({...legacy, 'cnz.entries.v1': '{broken'});
      expect(c.read(calculatorProvider).visaIso, '2021-06-15');
    });

    test('reset clears every entry', () async {
      final c = await make(legacy);
      c.read(calculatorProvider.notifier).addEntry('2024-03-10');
      c.read(calculatorProvider.notifier).reset();
      final prefs = await SharedPreferences.getInstance();
      expect(c.read(calculatorProvider).entries, isEmpty);
      expect(prefs.getString('cnz.entries.v1'), isNull);
      expect(prefs.getString('cnz.calculator.v1'), isNull);
    });
  });

  group('creating, selecting, editing and deleting entries', () {
    test('a new entry has its own date and no trips, is selected, and leaves the first entry untouched', () async {
      final c = await make(legacy);
      final n = c.read(calculatorProvider.notifier);
      final firstId = c.read(calculatorProvider).selectedId;
      final id = n.addEntry('2024-03-10');
      final s = c.read(calculatorProvider);
      expect(id, isNotNull);
      expect(s.selectedId, id);
      expect(s.visaIso, '2024-03-10');
      expect(s.trips, isEmpty);
      final first = s.entries.firstWhere((e) => e.id == firstId);
      expect(first.visaIso, '2021-06-15');
      expect(first.trips.single.id, 'a');
    });

    test('an entry for a date that already exists is refused and nothing changes', () async {
      final c = await make(legacy);
      expect(c.read(calculatorProvider.notifier).addEntry('2021-06-15'), isNull);
      expect(c.read(calculatorProvider).entries.length, 1);
    });

    test('each entry has its own result, equal to the engine run on that entry alone, and editing one never changes another', () async {
      final c = await make(legacy);
      final n = c.read(calculatorProvider.notifier);
      final a = c.read(calculatorProvider).selectedId;
      final before = c.read(entryResultsProvider)[a]!.earliestIso;
      final b = n.addEntry('2024-03-10')!;
      n.upsertTrip(trip('long', '2024-06-01', '2025-06-01')); // a year away, on entry B only
      final results = c.read(entryResultsProvider);
      expect(results[a]!.earliestIso, before, reason: 'entry A is unaffected by entry B');
      expect(results[a]!.earliestIso, findEarliestDate('2021-06-15', [trip('a', '2023-03-01', '2023-03-20')], '2026-11-25').earliestIso);
      expect(results[b]!.earliestIso, findEarliestDate('2024-03-10', [trip('long', '2024-06-01', '2025-06-01')], '2026-11-25').earliestIso);
      expect(results[b]!.earliestIso, isNot(findEarliestDate('2024-03-10', const [], '2026-11-25').earliestIso));
      // the date edit applies to the selected entry only
      n.setVisa('2024-04-01');
      expect(c.read(calculatorProvider).entries.firstWhere((e) => e.id == a).visaIso, '2021-06-15');
    });

    test('selecting an entry switches what the dashboard sees (result, residency date and trips)', () async {
      final c = await make(legacy);
      final n = c.read(calculatorProvider.notifier);
      final a = c.read(calculatorProvider).selectedId;
      n.addEntry('2024-03-10');
      expect(c.read(eligibilityProvider)!.visaIso, '2024-03-10');
      n.selectEntry(a);
      expect(c.read(eligibilityProvider)!.visaIso, '2021-06-15');
      expect(c.read(calculatorProvider).trips.single.id, 'a');
      n.selectEntry('does-not-exist');
      expect(c.read(calculatorProvider).selectedId, a);
    });

    test('deleting removes the entry and its trips, moves the selection, can be undone, and the last entry cannot be deleted', () async {
      final c = await make(legacy);
      final n = c.read(calculatorProvider.notifier);
      final a = c.read(calculatorProvider).selectedId;
      expect(n.removeEntry(a), isFalse, reason: 'last entry');
      final b = n.addEntry('2024-03-10')!;
      final removed = c.read(calculatorProvider).selected!;
      expect(n.removeEntry(b), isTrue);
      expect(c.read(calculatorProvider).selectedId, a);
      expect(c.read(calculatorProvider).entries.length, 1);
      n.restoreEntry(removed);
      expect(c.read(calculatorProvider).entries.length, 2);
      expect(c.read(calculatorProvider).selectedId, b);
    });
  });

  group('profile entries list', () {
    Future<ProviderContainer> pump(WidgetTester t, Map<String, Object> prefs) async {
      t.view.physicalSize = const Size(1080, 3000);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final c = await make(prefs);
      await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: EligibilityEntriesSection()))),
      ));
      return c;
    }

    testWidgets('lists every entry with its start date, status and progress, and marks the active one', (t) async {
      final c = await pump(t, legacy);
      c.read(calculatorProvider.notifier).addEntry('2024-03-10');
      await t.pumpAndSettle();
      expect(find.text('Residency from 15 Jun 2021'), findsOneWidget);
      expect(find.text('Residency from 10 Mar 2024'), findsOneWidget);
      expect(find.text('ACTIVE'), findsOneWidget);
      expect(find.textContaining('days in NZ today'), findsNWidgets(2));
      expect(find.text('Add another entry'), findsOneWidget);
      // the first entry (2021) is already eligible: status wording comes from its own result
      expect(find.text('Eligible now'), findsOneWidget);
      expect(find.textContaining('Earliest '), findsOneWidget);
    });

    testWidgets('tapping another entry makes it active and the dashboard result follows', (t) async {
      final c = await pump(t, legacy);
      final a = c.read(calculatorProvider).selectedId;
      c.read(calculatorProvider.notifier).addEntry('2024-03-10');
      await t.pumpAndSettle();
      expect(c.read(eligibilityProvider)!.visaIso, '2024-03-10');
      await t.tap(find.text('Residency from 15 Jun 2021'));
      await t.pumpAndSettle();
      expect(c.read(calculatorProvider).selectedId, a);
      expect(c.read(eligibilityProvider)!.visaIso, '2021-06-15');
      expect(find.text('ACTIVE'), findsOneWidget);
      expect(find.text('View details'), findsOneWidget);
    });

    testWidgets('delete asks first and removes only that entry (Undo is covered at state level)', (t) async {
      final c = await pump(t, legacy);
      c.read(calculatorProvider.notifier).addEntry('2024-03-10');
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(find.text('Delete this entry?'), findsOneWidget);
      await t.tap(find.text('DELETE'));
      await t.pumpAndSettle();
      expect(c.read(calculatorProvider).entries.length, 1);
      expect(c.read(calculatorProvider).visaIso, '2021-06-15');
      expect(find.text('Residency from 10 Mar 2024'), findsNothing);
    });

    testWidgets('fits a small phone with large text', (t) async {
      final c = await pump(t, legacy);
      t.view.physicalSize = const Size(640, 1280);
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearAllTestValues);
      c.read(calculatorProvider.notifier).addEntry('2024-03-10');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('a single entry cannot be deleted from the list', (t) async {
      await pump(t, legacy);
      await t.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Edit date'), findsOneWidget);
    });
  });
}
