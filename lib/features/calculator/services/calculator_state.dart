import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../models/presence.dart';
import 'dates.dart';

const minVisaYear = 1990;

/// The residency start date the first setup page starts on (01 / 01 / 2022). It is a real value, saved with the entry,
/// not a placeholder; it is only applied when no residency date exists yet.
const defaultResidencyIso = '2022-01-01';
const _storeKey = 'cnz.calculator.v1';

/// All eligibility entries and which one is selected. `cnz.calculator.v1` (the original single-entry key) is still
/// written with the selected entry, so older data and older app versions keep working.
const entriesStoreKey = 'cnz.entries.v1';

/// Pure validation of the visa date. Returns an error message or null.
String? validateVisaDate(String iso, [String? today]) {
  if (iso.isEmpty) return 'Enter the date your resident visa was granted.';
  if (!isValidIsoDate(iso)) return 'Enter a valid date.';
  if (toDayNumber(iso) > toDayNumber(today ?? todayIso())) {
    return 'Your resident visa date cannot be in the future.';
  }
  if (int.parse(iso.substring(0, 4)) < minVisaYear) {
    return 'Enter a date from $minVisaYear onwards.';
  }
  return null;
}

String newTripId() =>
    'trip_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${Random().nextInt(1 << 20).toRadixString(36)}';

/// One eligibility entry: a residency start date and the trips that belong to it. Entries are independent: each has its
/// own trips and its own result, calculated by the same engine.
class EligibilityEntry {
  const EligibilityEntry({required this.id, this.visaIso = '', this.trips = const []});
  final String id;
  final String visaIso;
  final List<Trip> trips;

  EligibilityEntry copyWith({String? visaIso, List<Trip>? trips}) =>
      EligibilityEntry(id: id, visaIso: visaIso ?? this.visaIso, trips: trips ?? this.trips);

  Map<String, dynamic> toJson() => {'id': id, 'visaIso': visaIso, 'trips': [for (final t in trips) t.toJson()]};

  static List<Trip> _tripsFrom(dynamic raw) => [
        for (final t in (raw as List? ?? const []))
          if (t is Map<String, dynamic> && isValidIsoDate('${t['departure']}') && isValidIsoDate('${t['return']}')) Trip.fromJson(t),
      ];

  factory EligibilityEntry.fromJson(Map<String, dynamic> j) =>
      EligibilityEntry(id: j['id'] as String, visaIso: (j['visaIso'] as String?) ?? '', trips: _tripsFrom(j['trips']));
}

/// The saved entries and the selected one. [visaIso] and [trips] are the selected entry's, so everything that worked
/// with a single residency date (dashboard, travel history, planner, widget) follows the selection unchanged.
class CalculatorState {
  const CalculatorState({this.entries = const [], this.selectedId = ''});
  final List<EligibilityEntry> entries;
  final String selectedId;

  EligibilityEntry? get selected {
    for (final e in entries) {
      if (e.id == selectedId) return e;
    }
    return entries.isEmpty ? null : entries.first;
  }

  String get visaIso => selected?.visaIso ?? '';
  List<Trip> get trips => selected?.trips ?? const [];
}

class CalculatorNotifier extends Notifier<CalculatorState> {
  @override
  CalculatorState build() {
    final prefs = ref.read(sharedPrefsProvider);
    final raw = prefs.getString(entriesStoreKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        final entries = [for (final e in (j['entries'] as List? ?? const [])) if (e is Map<String, dynamic>) EligibilityEntry.fromJson(e)];
        if (entries.isNotEmpty) return CalculatorState(entries: entries, selectedId: (j['selectedId'] as String?) ?? entries.first.id);
      } catch (_) {
        // fall through to the original single-entry data
      }
    }
    // Migration: a person with only the original single residency date and trips gets exactly one entry holding them.
    final legacy = prefs.getString(_storeKey);
    if (legacy == null) return const CalculatorState();
    try {
      final j = jsonDecode(legacy) as Map<String, dynamic>;
      final e = EligibilityEntry(id: newEntryId(), visaIso: (j['visaIso'] as String?) ?? '', trips: EligibilityEntry._tripsFrom(j['trips']));
      // Save the migrated entry now so its id stays the same on every launch (the saved eligibility result is keyed by it).
      // The original single-entry key is left untouched.
      prefs.setString(entriesStoreKey, jsonEncode({'v': 1, 'selectedId': e.id, 'entries': [e.toJson()]}));
      return CalculatorState(entries: [e], selectedId: e.id);
    } catch (_) {
      return const CalculatorState();
    }
  }

  void _persist(CalculatorState s) {
    final prefs = ref.read(sharedPrefsProvider);
    prefs.setString(entriesStoreKey, jsonEncode({'v': 1, 'selectedId': s.selected?.id ?? '', 'entries': [for (final e in s.entries) e.toJson()]}));
    final sel = s.selected;
    if (sel != null) {
      prefs.setString(_storeKey, jsonEncode({'visaIso': sel.visaIso, 'trips': [for (final t in sel.trips) t.toJson()]}));
    } else {
      prefs.remove(_storeKey);
    }
  }

  void _set(CalculatorState s) {
    state = s;
    _persist(s);
  }

  /// Applies [f] to the selected entry, creating the first entry if none exists yet.
  void _editSelected(EligibilityEntry Function(EligibilityEntry) f) {
    final sel = state.selected;
    if (sel == null) {
      final e = f(EligibilityEntry(id: newEntryId()));
      _set(CalculatorState(entries: [e], selectedId: e.id));
      return;
    }
    _set(CalculatorState(entries: [for (final e in state.entries) e.id == sel.id ? f(e) : e], selectedId: sel.id));
  }

  void setVisa(String iso) => _editSelected((e) => e.copyWith(visaIso: iso));

  void upsertTrip(Trip trip) => _editSelected((e) {
        final exists = e.trips.any((t) => t.id == trip.id);
        return e.copyWith(trips: exists ? [for (final t in e.trips) t.id == trip.id ? trip : t] : [...e.trips, trip]);
      });

  void removeTrip(String id) => _editSelected((e) => e.copyWith(trips: [for (final t in e.trips) if (t.id != id) t]));

  /// Makes another entry the one the dashboard, travel screens and widget show.
  void selectEntry(String id) {
    if (state.entries.every((e) => e.id != id) || state.selected?.id == id) return;
    _set(CalculatorState(entries: state.entries, selectedId: id));
  }

  /// Adds an entry with its own residency start date and no trips, and selects it. Returns its id, or null when an
  /// entry for that date already exists (nothing changes).
  String? addEntry(String visaIso) {
    if (state.entries.any((e) => e.visaIso == visaIso)) return null;
    final e = EligibilityEntry(id: newEntryId(), visaIso: visaIso);
    _set(CalculatorState(entries: [...state.entries, e], selectedId: e.id));
    return e.id;
  }

  /// Removes an entry and its trips. The last remaining entry cannot be removed (use Reset profile for that).
  /// If the selected entry is removed, the first remaining entry becomes selected.
  bool removeEntry(String id) {
    if (state.entries.length <= 1 || state.entries.every((e) => e.id != id)) return false;
    final rest = [for (final e in state.entries) if (e.id != id) e];
    _set(CalculatorState(entries: rest, selectedId: state.selected?.id == id ? rest.first.id : state.selectedId));
    return true;
  }

  /// Puts a removed entry back (Undo), keeping its trips, and selects it.
  void restoreEntry(EligibilityEntry e) {
    if (state.entries.any((x) => x.id == e.id)) return;
    _set(CalculatorState(entries: [...state.entries, e], selectedId: e.id));
  }

  void reset() {
    state = const CalculatorState();
    final prefs = ref.read(sharedPrefsProvider);
    prefs.remove(_storeKey);
    prefs.remove(entriesStoreKey);
  }
}

String newEntryId() => 'entry_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${Random().nextInt(1 << 20).toRadixString(36)}';

final calculatorProvider =
    NotifierProvider<CalculatorNotifier, CalculatorState>(
        CalculatorNotifier.new);
