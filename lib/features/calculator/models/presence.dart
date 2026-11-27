/// NZ citizenship presence calculator.
///
/// Rules (Citizenship Act 1977 as summarised by DIA and citizenshipnz.com):
///  - at least 1,350 days in New Zealand, as a resident, in the 5 years before the application date, and
///  - at least 240 days in each of five 12-month blocks counted BACKWARDS from the application date.
///
/// Assumptions (not legal advice; DIA has not published its boundary-day treatment):
///  - Only days on/after the resident-visa date count; the visa date itself counts.
///  - Departure and return days count as days in NZ; only days strictly between are outside NZ.
///  - Days not covered by a trip are assumed to be in NZ, including future days.
///  - The application day is not in the window (the newest block ends the day before).
///  - 29 February boundaries use 28 February in non-leap years.
///  - Overlapping or touching trips are merged before counting.
library;

import '../services/dates.dart';

const int requiredTotalDays = 1350;
const int requiredDaysPerBlock = 240;
const int blockCount = 5;
const int searchHorizonYears = 25;

class Trip {
  const Trip(
      {required this.id, required this.departure, required this.returned});
  final String id;
  final String departure;
  final String returned;

  Map<String, dynamic> toJson() =>
      {'id': id, 'departure': departure, 'return': returned};
  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
      id: j['id'] as String,
      departure: j['departure'] as String,
      returned: j['return'] as String);
}

enum TripIssueCode { invalidDate, returnBeforeDeparture, beforeVisa, overlap }

class TripIssue {
  const TripIssue(this.tripId, this.code, this.isError, this.message);
  final String tripId;
  final TripIssueCode code;
  final bool isError;
  final String message;
}

class BlockResult {
  const BlockResult({
    required this.index,
    required this.startIso,
    required this.endIso,
    required this.lengthDays,
    required this.residentDays,
    required this.daysAway,
    required this.daysPresent,
  });
  final int index; // 1 = most recent .. 5 = oldest
  final String startIso;
  final String endIso;
  final int lengthDays;
  final int residentDays;
  final int daysAway;
  final int daysPresent;
  int get required => requiredDaysPerBlock;
  bool get passes => daysPresent >= requiredDaysPerBlock;
  int get shortfall => passes ? 0 : requiredDaysPerBlock - daysPresent;
}

class PresenceAt {
  const PresenceAt({
    required this.applicationIso,
    required this.windowStartIso,
    required this.windowEndIso,
    required this.totalDays,
    required this.blocks,
  });
  final String applicationIso;
  final String windowStartIso;
  final String windowEndIso;
  final int totalDays;
  final List<BlockResult> blocks;
  int get totalShortfall =>
      totalDays >= requiredTotalDays ? 0 : requiredTotalDays - totalDays;
  bool get passesTotal => totalDays >= requiredTotalDays;
  bool get passesBlocks => blocks.every((b) => b.passes);
  bool get passes => passesTotal && passesBlocks;
}

enum EligibilityStatus { eligibleNow, eligibleLater, notFound }

class MergedTrip {
  const MergedTrip(this.departure, this.returned, this.daysAway);
  final String departure;
  final String returned;
  final int daysAway;
}

class EligibilityResult {
  const EligibilityResult({
    required this.status,
    required this.todayIso,
    required this.visaIso,
    required this.atToday,
    required this.mergedTrips,
    required this.issues,
    required this.limitedByOldestBlock,
    this.earliestIso,
    this.firstEverIso,
    this.atEarliest,
    this.daysUntilEarliest,
  });
  final EligibilityStatus status;
  final String todayIso;
  final String visaIso;
  final String? earliestIso;
  final String? firstEverIso;
  final PresenceAt? atEarliest;
  final PresenceAt atToday;
  final int? daysUntilEarliest;
  final List<MergedTrip> mergedTrips;
  final List<TripIssue> issues;
  final bool limitedByOldestBlock;
}

class _Away {
  _Away(this.from, this.to);
  int from;
  int to;
}

/// Validates trips against each other and the visa date. Pure.
List<TripIssue> validateTrips(String visaIso, List<Trip> trips) {
  final issues = <TripIssue>[];
  final visa = isValidIsoDate(visaIso) ? toDayNumber(visaIso) : null;
  final valid = <({Trip t, int d, int r})>[];
  for (final t in trips) {
    if (!isValidIsoDate(t.departure) || !isValidIsoDate(t.returned)) {
      issues.add(TripIssue(t.id, TripIssueCode.invalidDate, true,
          'Enter a valid departure and return date.'));
      continue;
    }
    final d = toDayNumber(t.departure), r = toDayNumber(t.returned);
    if (r < d) {
      issues.add(TripIssue(t.id, TripIssueCode.returnBeforeDeparture, true,
          'Return date must be on or after the departure date.'));
      continue;
    }
    if (visa != null && r <= visa) {
      issues.add(TripIssue(t.id, TripIssueCode.beforeVisa, false,
          'This trip ended before your resident visa date, so it does not affect the result.'));
    }
    valid.add((t: t, d: d, r: r));
  }
  final sorted = [...valid]..sort((a, b) => a.d != b.d ? a.d - b.d : a.r - b.r);
  // Sorted by start, so a trip overlaps an earlier one exactly when it starts on/before the previous trip's return.
  for (var i = 0; i + 1 < sorted.length; i++) {
    if (sorted[i + 1].d <= sorted[i].r) {
      issues.add(TripIssue(sorted[i + 1].t.id, TripIssueCode.overlap, false,
          'This trip overlaps another trip. Overlapping days are only counted once.'));
    }
  }
  return issues;
}

List<_Away> _mergeAway(List<Trip> trips) {
  final raw = <_Away>[];
  for (final t in trips) {
    if (!isValidIsoDate(t.departure) || !isValidIsoDate(t.returned)) continue;
    final d = toDayNumber(t.departure), r = toDayNumber(t.returned);
    if (r < d) continue;
    final from = d + 1, to = r - 1;
    if (to >= from) raw.add(_Away(from, to));
  }
  raw.sort((a, b) => a.from - b.from);
  final out = <_Away>[];
  for (final a in raw) {
    if (out.isNotEmpty && a.from <= out.last.to + 1) {
      if (a.to > out.last.to) out.last.to = a.to;
    } else {
      out.add(_Away(a.from, a.to));
    }
  }
  return out;
}

int _awayCount(List<_Away> iv, int a, int b) {
  if (b < a) return 0;
  var total = 0;
  for (final x in iv) {
    if (x.to < a) continue;
    if (x.from > b) break;
    total += (x.to < b ? x.to : b) - (x.from > a ? x.from : a) + 1;
  }
  return total;
}

PresenceAt _evaluate(int visa, List<_Away> iv, int application) {
  final blocks = <BlockResult>[];
  var total = 0;
  for (var k = 0; k < blockCount; k++) {
    final start = addYears(application, -(k + 1));
    final end = addYears(application, -k) - 1;
    final countFrom = start > visa ? start : visa;
    final resident = end >= countFrom ? end - countFrom + 1 : 0;
    final away = resident > 0 ? _awayCount(iv, countFrom, end) : 0;
    final present = resident - away;
    total += present;
    blocks.add(BlockResult(
      index: k + 1,
      startIso: fromDayNumber(start),
      endIso: fromDayNumber(end),
      lengthDays: end - start + 1,
      residentDays: resident,
      daysAway: away,
      daysPresent: present,
    ));
  }
  return PresenceAt(
    applicationIso: fromDayNumber(application),
    windowStartIso: blocks.last.startIso,
    windowEndIso: blocks.first.endIso,
    totalDays: total,
    blocks: blocks,
  );
}

/// Presence breakdown if the user applied on [applicationIso].
PresenceAt presenceOnDate(
        String visaIso, List<Trip> trips, String applicationIso) =>
    _evaluate(
        toDayNumber(visaIso), _mergeAway(trips), toDayNumber(applicationIso));

/// Finds the earliest passing application date on/after today, by testing every candidate day.
EligibilityResult findEarliestDate(
    String visaIso, List<Trip> trips, String todayIsoStr) {
  final visa = toDayNumber(visaIso);
  final today = toDayNumber(todayIsoStr);
  final merged = _mergeAway(trips);
  final issues = validateTrips(visaIso, trips);
  final start = visa + 1;
  final end =
      (today > visa ? today : visa) + (searchHorizonYears * 365.25).round();

  int? firstEver;
  int? earliest;
  for (var a = start; a <= end; a++) {
    if (a < today && firstEver != null) continue;
    if (_evaluate(visa, merged, a).passes) {
      firstEver ??= a;
      if (a >= today) {
        earliest = a;
        break;
      }
    }
  }

  final base = today > start ? today : start;
  final atToday = _evaluate(visa, merged, base);
  final status = atToday.passes
      ? EligibilityStatus.eligibleNow
      : (earliest != null
          ? EligibilityStatus.eligibleLater
          : EligibilityStatus.notFound);
  final shown = status == EligibilityStatus.eligibleNow ? base : earliest;

  var limited = false;
  final target = firstEver ?? earliest;
  if (target != null) {
    for (var a = start; a <= end; a++) {
      if (_evaluate(visa, const [], a).passes) {
        limited = target == a;
        break;
      }
    }
  }

  return EligibilityResult(
    status: status,
    todayIso: todayIsoStr,
    visaIso: visaIso,
    earliestIso: status == EligibilityStatus.eligibleNow
        ? fromDayNumber(base)
        : (earliest != null ? fromDayNumber(earliest) : null),
    firstEverIso: firstEver != null ? fromDayNumber(firstEver) : null,
    atEarliest: shown != null ? _evaluate(visa, merged, shown) : null,
    atToday: atToday,
    daysUntilEarliest:
        earliest != null ? (earliest - today < 0 ? 0 : earliest - today) : null,
    mergedTrips: [
      for (final m in merged)
        MergedTrip(fromDayNumber(m.from - 1), fromDayNumber(m.to + 1),
            m.to - m.from + 1)
    ],
    issues: issues,
    limitedByOldestBlock: limited,
  );
}

/// Merged "days outside NZ" for a trip list (exposed for tests).
List<(int, int)> mergedAwayRanges(List<Trip> trips) =>
    [for (final a in _mergeAway(trips)) (a.from, a.to)];

int maxDaysAway(int blockLengthDays) => blockLengthDays - requiredDaysPerBlock;
