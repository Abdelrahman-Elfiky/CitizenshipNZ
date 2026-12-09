import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calculator/models/api_calc.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calc_api.dart';
import '../../calculator/services/saved_results.dart';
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

/// The website calculator client. Tests override it with a fake transport.
final calcApiProvider = Provider<CalcApi>((ref) => CalcApi());

/// The website's answer for one request body (see [calcRequestBody]). Null whenever it is unavailable for any reason.
/// Cached per body, so each input is asked at most once; today is part of the key via [todayProvider].
final apiCalcProvider = FutureProvider.family<ApiCalc?, ({String body, String today})>((ref, k) =>
    ref.read(calcApiProvider).calculate(k.body, k.today));

/// Local result for every saved entry, from the on-device engine. Available immediately and offline.
final localResultsProvider = Provider<Map<String, EligibilityResult?>>((ref) {
  final s = ref.watch(calculatorProvider);
  final today = ref.watch(todayProvider);
  return {
    for (final e in s.entries) e.id: validateVisaDate(e.visaIso, today) != null ? null : findEarliestDate(e.visaIso, e.trips, today),
  };
});

/// Request for the selected entry, or null when there is nothing to ask (no valid residency date, or no network access in tests).
({String body, String today})? selectedApiRequestOf(CalculatorState s, String today, CalcApi api) {
  final e = s.selected;
  if (e == null || validateVisaDate(e.visaIso, today) != null || !api.enabled) return null;
  final req = calcRequestBody(e.visaIso, e.trips);
  return req == null ? null : (body: req.body, today: today);
}

/// The website's answer for the selected entry: loading, an answer, or data(null) when it could not be reached.
final selectedApiProvider = Provider<AsyncValue<ApiCalc?>?>((ref) {
  final k = selectedApiRequestOf(ref.watch(calculatorProvider), ref.watch(todayProvider), ref.watch(calcApiProvider));
  return k == null ? null : ref.watch(apiCalcProvider(k));
});

final _loggedMismatch = <String>{};

/// Applies the website's answer to the local one and notes (debug log only) when they disagree. The API's answer is the
/// one shown.
EligibilityResult mergeApi(EligibilityResult local, ApiCalc api) {
  final merged = local.withApi(api);
  final diffs = <String>[
    if (merged.status != local.status) 'status ${local.status.name} vs ${merged.status.name}',
    if (local.earliestIso != api.earliestIso) 'earliest ${local.earliestIso} vs ${api.earliestIso}',
    if (local.status == EligibilityStatus.eligibleLater && local.daysUntilEarliest != api.daysUntil) 'days ${local.daysUntilEarliest} vs ${api.daysUntil}',
    if (local.atToday.totalDays != api.totalToday) 'total ${local.atToday.totalDays} vs ${api.totalToday}',
  ];
  if (diffs.isNotEmpty && _loggedMismatch.add('${local.visaIso}|${local.todayIso}|${diffs.join()}')) {
    recordCalcMismatch(diffs.join('; '));
  }
  return merged;
}

/// Where an entry's figures come from.
///  - online: the website just answered (or the app runs without network access, as in tests).
///  - saved: the website could not be reached; the last successful answer saved on this phone is shown.
///  - checking: first request in flight and nothing saved yet.
///  - needsConnection: could not reach the website and nothing is saved, so there is no result to show.
enum CalcStatus { noResidency, checking, needsConnection, online, saved }

class CalcView {
  const CalcView(this.status, {this.result, this.savedAtIso, this.stale = false, this.loading = false});
  final CalcStatus status;
  final EligibilityResult? result;

  /// Date (NZ) the saved answer was calculated.
  final String? savedAtIso;

  /// The saved answer is for older dates than the ones now entered (changed offline).
  final bool stale;

  /// A request is still in flight.
  final bool loading;
}

/// What each entry shows. A NEW calculation needs the website; offline the last saved answer is shown unchanged and is
/// never overwritten by a failure. No local fallback figure is ever shown in place of a missing one.
final entryViewsProvider = Provider<Map<String, CalcView>>((ref) {
  final entries = ref.watch(calculatorProvider).entries;
  final today = ref.watch(todayProvider);
  final api = ref.watch(calcApiProvider);
  final saved = ref.watch(savedResultsProvider);
  final local = ref.watch(localResultsProvider);
  final out = <String, CalcView>{};
  for (final e in entries) {
    final l = local[e.id];
    if (l == null) {
      out[e.id] = const CalcView(CalcStatus.noResidency);
      continue;
    }
    final req = api.enabled ? calcRequestBody(e.visaIso, e.trips) : null;
    if (req == null) {
      // No network access (tests) or the request cannot be made: the on-device engine answers.
      out[e.id] = CalcView(CalcStatus.online, result: l);
      continue;
    }
    final av = ref.watch(apiCalcProvider((body: req.body, today: today)));
    final fresh = av.valueOrNull;
    if (fresh != null) {
      Future.microtask(() {
        try {
          ref.read(savedResultsProvider.notifier).save(e.id, req.body, fresh);
        } on Object {
          // provider already disposed
        }
      });
      out[e.id] = CalcView(CalcStatus.online, result: mergeApi(l, fresh));
      continue;
    }
    final sv = saved[e.id];
    if (sv != null) {
      final inp = sv.inputs;
      final base = validateVisaDate(inp.visaIso, today) == null ? findEarliestDate(inp.visaIso, inp.trips, today) : null;
      if (base != null) {
        out[e.id] = CalcView(CalcStatus.saved,
            result: base.withApi(sv.api.asOf(today)), savedAtIso: sv.savedAtIso, stale: sv.body != req.body, loading: av.isLoading);
        continue;
      }
    }
    out[e.id] = CalcView(av.isLoading ? CalcStatus.checking : CalcStatus.needsConnection, loading: av.isLoading);
  }
  return out;
});

/// The result for every saved entry (null where there is nothing verified to show).
final entryResultsProvider = Provider<Map<String, EligibilityResult?>>((ref) =>
    {for (final e in ref.watch(entryViewsProvider).entries) e.key: e.value.result});

/// The selected entry's view: status, result and saved date.
final calcViewProvider = Provider<CalcView>((ref) {
  final id = ref.watch(calculatorProvider.select((s) => s.selected?.id));
  if (id == null) return const CalcView(CalcStatus.noResidency);
  return ref.watch(entryViewsProvider)[id] ?? const CalcView(CalcStatus.noResidency);
});

/// The selected entry's eligibility result, which the dashboard, timeline and widget show. Null until a valid residency
/// date exists and a verified or saved answer is available.
final eligibilityProvider = Provider<EligibilityResult?>((ref) => ref.watch(calcViewProvider.select((v) => v.result)));

/// Asks the website again for the selected entry (the Retry buttons).
void retryCalculation(WidgetRef ref) {
  final k = selectedApiRequestOf(ref.read(calculatorProvider), ref.read(todayProvider), ref.read(calcApiProvider));
  if (k != null) ref.invalidate(apiCalcProvider(k));
}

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

typedef Impact = ({String? without, String? withTrip, int? deltaDays});

Impact _impactOf(String? without, String? withTrip) => (
      without: without,
      withTrip: withTrip,
      deltaDays: (without != null && withTrip != null) ? toDayNumber(withTrip) - toDayNumber(without) : null,
    );

String? _variantDate(ApiVariant? v) => v != null && v.ok ? v.earliestIso : null;

/// [impactOfTrip] answered by the website calculator with one request: the trips as they are, plus a variant that adds
/// [candidate]. Null on any failure (the caller keeps the local answer).
Future<Impact?> impactOfTripViaApi(CalcApi api, String visaIso, List<Trip> others, Trip candidate, String todayIsoStr) async {
  final req = calcRequestBody(visaIso, others, variants: [(id: 'with', skip: const [], add: [candidate])]);
  if (req == null) return null;
  final r = await api.calculate(req.body, todayIsoStr);
  if (r == null) return null;
  final v = r.variants['with'];
  if (v == null) return null;
  return _impactOf(r.earliestIso, _variantDate(v));
}

/// Planner figures from one request: for every trip the date with all trips and without just that trip, and the date
/// with none of the planned trips.
class PlannerApi {
  const PlannerApi({required this.withAll, required this.baseline, required this.without});
  final String? withAll;
  final String? baseline;

  /// Trip id -> earliest date without that trip.
  final Map<String, String?> without;
}

({String body, Map<String, int> index, List<Trip> sent})? plannerRequest(String visaIso, List<Trip> all, List<Trip> planned) {
  final probe = calcRequestBody(visaIso, all);
  if (probe == null) return null;
  final sent = probe.sent;
  final idx = <String, int>{
    for (final t in planned)
      if (sent.indexOf(t) >= 0) t.id: sent.indexOf(t)
  };
  final req = calcRequestBody(visaIso, all, variants: [
    (id: 'base', skip: idx.values.toList(), add: const []),
    for (final e in idx.entries) (id: 'x${e.value}', skip: [e.value], add: const []),
  ]);
  return req == null ? null : (body: req.body, index: idx, sent: sent);
}

PlannerApi? plannerFromApi(ApiCalc r, Map<String, int> index) {
  final base = r.variants['base'];
  if (base == null && index.isNotEmpty) return null;
  return PlannerApi(
    withAll: r.earliestIso,
    baseline: index.isEmpty ? r.earliestIso : _variantDate(base),
    without: {
      for (final e in index.entries) e.key: _variantDate(r.variants['x${e.value}']),
    },
  );
}

/// Trips that have started (departure today or earlier) are history; later ones are planned.
bool isPlannedTrip(Trip t, String todayIsoStr) =>
    isValidIsoDate(t.departure) &&
    toDayNumber(t.departure) > toDayNumber(todayIsoStr);
