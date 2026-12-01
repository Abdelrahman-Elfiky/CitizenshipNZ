import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calculator/models/presence.dart';
import '../../calculator/services/calculator_state.dart';
import '../../calculator/services/dates.dart';

/// Today's local date (ISO). Rolls over at midnight and can be refreshed when the app resumes,
/// so every figure derived from it stays current without reopening anything.
class TodayNotifier extends Notifier<String> {
  Timer? _timer;

  @override
  String build() {
    ref.onDispose(() => _timer?.cancel());
    _scheduleMidnight();
    return todayIso();
  }

  void _scheduleMidnight() {
    _timer?.cancel();
    // Counted in New Zealand time, like the website's calculator (see todayIso).
    final nz = nzWallClock();
    final nextNz = DateTime.utc(nz.year, nz.month, nz.day + 1, 0, 0, 5);
    _timer = Timer(nextNz.difference(nz), () {
      refresh();
      _scheduleMidnight();
    });
  }

  void refresh() {
    final t = todayIso();
    if (t != state) state = t;
    _scheduleMidnight();
  }
}

final todayProvider =
    NotifierProvider<TodayNotifier, String>(TodayNotifier.new);

/// The result for every saved entry, each calculated on its own by the same engine (an entry never affects another).
/// Null for an entry whose residency date is missing or invalid. Recomputed when entries or the date change.
final entryResultsProvider = Provider<Map<String, EligibilityResult?>>((ref) {
  final s = ref.watch(calculatorProvider);
  final today = ref.watch(todayProvider);
  return {
    for (final e in s.entries) e.id: validateVisaDate(e.visaIso, today) != null ? null : findEarliestDate(e.visaIso, e.trips, today),
  };
});

/// The selected entry's eligibility result, which the dashboard, timeline and widget show. Null until a valid residency
/// date exists.
final eligibilityProvider = Provider<EligibilityResult?>((ref) {
  final id = ref.watch(calculatorProvider.select((s) => s.selected?.id));
  if (id == null) return null;
  return ref.watch(entryResultsProvider)[id];
});

/// Progress towards the earliest eligibility date, 0..1: how much of the time between the residency start
/// and the earliest date has passed. 1 when eligible today. Derived, never stored.
double eligibilityProgress(EligibilityResult r) {
  switch (r.status) {
    case EligibilityStatus.eligibleNow:
      return 1;
    case EligibilityStatus.notFound:
      return 0;
    case EligibilityStatus.eligibleLater:
      final total = toDayNumber(r.earliestIso!) - toDayNumber(r.visaIso);
      if (total <= 0) return 1;
      final done = toDayNumber(r.todayIso) - toDayNumber(r.visaIso);
      return (done / total).clamp(0.0, 1.0);
  }
}

/// A short, honest message that matches where the user is. No promises about the outcome.
String motivationalMessage(EligibilityResult r, double progress) {
  switch (r.status) {
    case EligibilityStatus.eligibleNow:
      return 'You meet both presence rules today. Check the official DIA calculator, then get your documents ready.';
    case EligibilityStatus.notFound:
      return 'We could not find a date with the trips entered. Check your dates, or ask DIA or a licensed adviser.';
    case EligibilityStatus.eligibleLater:
      final d = r.daysUntilEarliest ?? 0;
      if (d <= 30) return 'Almost there. Start gathering your documents now.';
      if (progress >= 0.75) {
        return 'Great progress. The finish line is in sight.';
      }
      if (progress >= 0.5) return "You're past halfway. Keep going.";
      if (progress >= 0.25) {
        return 'A solid start. Every day in New Zealand counts.';
      }
      return 'Your journey has begun. Check back any time to see how it moves.';
  }
}

/// Days outside NZ within the five-year window ending the day before the application date.
int daysOutsideInWindow(PresenceAt p) =>
    p.blocks.fold<int>(0, (n, b) => n + b.daysAway);

/// How a trip changes the earliest eligibility date: the date with and without it, and the shift in days.
/// Uses the same engine as everything else. `deltaDays` is null when either calculation finds no date.
({String? without, String? withTrip, int? deltaDays}) impactOfTrip(
    String visaIso, List<Trip> others, Trip candidate, String todayIsoStr) {
  final without = findEarliestDate(visaIso, others, todayIsoStr).earliestIso;
  final withTrip =
      findEarliestDate(visaIso, [...others, candidate], todayIsoStr)
          .earliestIso;
  final delta = (without != null && withTrip != null)
      ? toDayNumber(withTrip) - toDayNumber(without)
      : null;
  return (without: without, withTrip: withTrip, deltaDays: delta);
}

/// Trips that have started (departure today or earlier) are history; later ones are planned.
bool isPlannedTrip(Trip t, String todayIsoStr) =>
    isValidIsoDate(t.departure) &&
    toDayNumber(t.departure) > toDayNumber(todayIsoStr);
