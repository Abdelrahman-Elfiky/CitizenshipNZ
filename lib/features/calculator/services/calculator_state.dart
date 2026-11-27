import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../models/presence.dart';
import 'dates.dart';

const minVisaYear = 1990;
const _storeKey = 'cnz.calculator.v1';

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

/// The residency start date and trips. The eligibility result is derived from these (see eligibilityProvider).
class CalculatorState {
  const CalculatorState({this.visaIso = '', this.trips = const []});
  final String visaIso;
  final List<Trip> trips;

  CalculatorState copyWith({String? visaIso, List<Trip>? trips}) =>
      CalculatorState(
          visaIso: visaIso ?? this.visaIso, trips: trips ?? this.trips);
}

class CalculatorNotifier extends Notifier<CalculatorState> {
  @override
  CalculatorState build() {
    final raw = ref.read(sharedPrefsProvider).getString(_storeKey);
    if (raw == null) return const CalculatorState();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final trips = [
        for (final t in (j['trips'] as List? ?? const []))
          if (t is Map<String, dynamic> &&
              isValidIsoDate('${t['departure']}') &&
              isValidIsoDate('${t['return']}'))
            Trip.fromJson(t),
      ];
      return CalculatorState(
          visaIso: (j['visaIso'] as String?) ?? '', trips: trips);
    } catch (_) {
      return const CalculatorState();
    }
  }

  void _persist(CalculatorState s) {
    ref.read(sharedPrefsProvider).setString(
        _storeKey,
        jsonEncode({
          'visaIso': s.visaIso,
          'trips': [for (final t in s.trips) t.toJson()]
        }));
  }

  void _set(CalculatorState s) {
    state = s;
    _persist(s);
  }

  void setVisa(String iso) => _set(state.copyWith(visaIso: iso));

  void upsertTrip(Trip trip) {
    final exists = state.trips.any((t) => t.id == trip.id);
    _set(state.copyWith(
      trips: exists
          ? [for (final t in state.trips) t.id == trip.id ? trip : t]
          : [...state.trips, trip],
    ));
  }

  void removeTrip(String id) => _set(state.copyWith(trips: [
        for (final t in state.trips)
          if (t.id != id) t
      ]));

  void reset() {
    state = const CalculatorState();
    ref.read(sharedPrefsProvider).remove(_storeKey);
  }
}

final calculatorProvider =
    NotifierProvider<CalculatorNotifier, CalculatorState>(
        CalculatorNotifier.new);
