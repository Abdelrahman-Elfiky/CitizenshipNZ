import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/calculator/services/dates.dart';
import 'package:flutter_test/flutter_test.dart';

Trip trip(String id, String dep, String ret) =>
    Trip(id: id, departure: dep, returned: ret);

void main() {
  group('date helpers', () {
    test('validates real calendar dates only', () {
      expect(isValidIsoDate('2024-02-29'), isTrue);
      expect(isValidIsoDate('2023-02-29'), isFalse);
      expect(isValidIsoDate('2023-13-01'), isFalse);
      expect(isValidIsoDate('nope'), isFalse);
    });
    test('round-trips day numbers', () {
      expect(fromDayNumber(toDayNumber('2026-02-10')), '2026-02-10');
      expect(daysBetween('2024-02-28', '2024-03-01'), 2);
    });
    test('moves 29 February to 1 March in non-leap years (as the website does)', () {
      expect(
          fromDayNumber(addYears(toDayNumber('2024-02-29'), -1)), '2023-03-01');
      expect(
          fromDayNumber(addYears(toDayNumber('2024-02-29'), 4)), '2028-02-29');
    });
    test('humanizes spans', () {
      expect(humanizeSpan('2026-11-25', '2027-05-15'),
          '5 months and 20 days'.replaceAll(' and 20 days', ' and 20 days'));
      expect(humanizeSpan('2026-01-01', '2026-01-11'), '10 days');
    });
  });

  group('already eligible users', () {
    test('eligible now with an old visa and no trips', () {
      final r = findEarliestDate('2015-01-01', [], '2026-11-25');
      expect(r.status, EligibilityStatus.eligibleNow);
      expect(r.earliestIso, '2026-11-25');
      expect(r.atEarliest!.totalDays, 1826);
      expect(r.atEarliest!.blocks.every((b) => b.passes), isTrue);
    });
    test('stays eligible with a few short trips', () {
      final trips = [
        trip('a', '2022-03-01', '2022-03-15'),
        trip('b', '2024-07-01', '2024-07-20')
      ];
      expect(findEarliestDate('2018-06-01', trips, '2026-11-25').status,
          EligibilityStatus.eligibleNow);
    });
  });

  group('users who are not yet eligible', () {
    test('matches the published 4 years 8 months example', () {
      final r = findEarliestDate('2021-06-15', [], '2025-01-01');
      expect(r.status, EligibilityStatus.eligibleLater);
      expect(r.earliestIso, '2026-02-10');
      expect(daysBetween('2021-06-15', '2026-02-10'), 1701);
      expect(r.limitedByOldestBlock, isTrue);
      final day = presenceOnDate('2021-06-15', [], '2026-02-09');
      expect(day.passes, isFalse);
      expect(day.blocks[4].daysPresent, 239);
      expect(
          presenceOnDate('2021-06-15', [], '2026-02-10').blocks[4].daysPresent,
          240);
    });
    test('reports days remaining', () {
      final r = findEarliestDate('2024-06-01', [], '2026-11-25');
      expect(r.status, EligibilityStatus.eligibleLater);
      expect(r.daysUntilEarliest, daysBetween('2026-11-25', r.earliestIso!));
      expect(r.atToday.passes, isFalse);
      expect(r.atToday.totalShortfall, greaterThan(0));
    });
    test('not eligible on the visa date itself', () {
      expect(findEarliestDate('2026-11-01', [], '2026-11-25').atToday.passes,
          isFalse);
    });
  });

  group('multiple trips and the 240-day annual rule', () {
    test('delays the date when a long trip breaks a block', () {
      final none = findEarliestDate('2020-01-01', [], '2026-11-25');
      final r = findEarliestDate('2020-01-01',
          [trip('long', '2025-03-01', '2025-09-17')], '2026-11-25');
      expect(none.status, EligibilityStatus.eligibleNow);
      expect(r.status, EligibilityStatus.eligibleLater);
      expect(
          toDayNumber(r.earliestIso!), greaterThan(toDayNumber('2026-11-25')));
      expect(r.atToday.passesBlocks, isFalse);
      expect(r.atToday.passesTotal, isTrue);
    });
    test('sums several trips across blocks', () {
      final trips = [
        trip('1', '2022-01-10', '2022-02-10'),
        trip('2', '2023-06-01', '2023-06-30'),
        trip('3', '2025-12-01', '2025-12-20'),
      ];
      final p = presenceOnDate('2015-01-01', trips, '2026-11-25');
      final away = p.blocks.fold<int>(0, (s, b) => s + b.daysAway);
      expect(away, 30 + 28 + 18);
      expect(p.totalDays, 1826 - away);
    });
    test('fails the total when each block passes but travel is heavy', () {
      final trips = [
        for (var y = 2021; y <= 2025; y++) trip('t$y', '$y-04-30', '$y-08-20')
      ];
      final p = presenceOnDate('2010-01-01', trips, '2026-04-23');
      expect(p.blocks.every((b) => b.passes), isTrue);
      expect(p.passesTotal, isFalse);
    });
  });

  group('overlapping trips', () {
    test('merges overlapping absences', () {
      final m = mergedAwayRanges([
        trip('a', '2024-01-01', '2024-01-20'),
        trip('b', '2024-01-10', '2024-02-05')
      ]);
      expect(m, hasLength(1));
      expect(m[0].$2 - m[0].$1 + 1, 34);
    });
    test('does not double count', () {
      final a = presenceOnDate(
          '2010-01-01',
          [
            trip('a', '2024-01-01', '2024-01-20'),
            trip('b', '2024-01-10', '2024-02-05')
          ],
          '2026-11-25');
      final b = presenceOnDate(
          '2010-01-01', [trip('c', '2024-01-01', '2024-02-05')], '2026-11-25');
      expect(a.totalDays, b.totalDays);
    });
    test('warns about overlaps regardless of entry order', () {
      final issues = validateTrips('2010-01-01', [
        trip('b', '2024-01-10', '2024-02-05'),
        trip('a', '2024-01-01', '2024-01-20')
      ]);
      expect(issues.any((i) => i.code == TripIssueCode.overlap), isTrue);
    });
  });

  group('leap years and block lengths', () {
    test('126 days away allowed in a leap block, 125 otherwise', () {
      expect(maxDaysAway(365), 125);
      expect(maxDaysAway(366), 126);
      final p = presenceOnDate('2000-01-01', [], '2025-03-01');
      expect(p.blocks[0].lengthDays, 365);
      expect(p.blocks[1].lengthDays, 366);
    });
    test('leap block passes at 126 away and fails at 127', () {
      List<Trip> make(int away) {
        final dep = toDayNumber('2023-04-01');
        return [trip('x', fromDayNumber(dep), fromDayNumber(dep + away + 1))];
      }

      expect(
          presenceOnDate('2000-01-01', make(126), '2025-03-01')
              .blocks[1]
              .passes,
          isTrue);
      expect(
          presenceOnDate('2000-01-01', make(127), '2025-03-01')
              .blocks[1]
              .passes,
          isFalse);
    });
    test('normal year limited to 125 days away', () {
      List<Trip> make(int away) => [
            trip('x', '2024-04-01',
                fromDayNumber(toDayNumber('2024-04-01') + away + 1))
          ];
      expect(
          presenceOnDate('2000-01-01', make(125), '2025-03-01')
              .blocks[0]
              .passes,
          isTrue);
      expect(
          presenceOnDate('2000-01-01', make(126), '2025-03-01')
              .blocks[0]
              .passes,
          isFalse);
    });
    test('visa granted on 29 February', () {
      final r = findEarliestDate('2020-02-29', [], '2024-01-01');
      expect(r.status, EligibilityStatus.eligibleLater);
      final e = r.earliestIso!;
      expect(presenceOnDate('2020-02-29', [], e).passes, isTrue);
      expect(
          presenceOnDate('2020-02-29', [], fromDayNumber(toDayNumber(e) - 1))
              .passes,
          isFalse);
    });
  });

  group('trips crossing annual block boundaries', () {
    test('splits a trip across two blocks', () {
      final p = presenceOnDate(
          '2015-01-01', [trip('x', '2025-06-21', '2025-07-11')], '2026-07-01');
      expect(p.blocks[0].daysAway, 10);
      expect(p.blocks[1].daysAway, 9);
    });
    test('boundary-sensitive split', () {
      final a = presenceOnDate(
          '2015-01-01', [trip('x', '2025-06-01', '2025-10-27')], '2026-07-01');
      expect(a.blocks[0].daysAway + a.blocks[1].daysAway, 147);
      expect(a.blocks[1].daysAway, 29);
      expect(a.blocks[0].daysAway, 118);
    });
  });

  group('invalid date ranges', () {
    test('flags return before departure and ignores it in the maths', () {
      final bad = trip('bad', '2024-05-10', '2024-05-01');
      final issues = validateTrips('2015-01-01', [bad]);
      expect(issues.first.code, TripIssueCode.returnBeforeDeparture);
      expect(issues.first.isError, isTrue);
      expect(mergedAwayRanges([bad]), isEmpty);
    });
    test('flags invalid dates', () {
      expect(
          validateTrips('2015-01-01', [trip('x', '2024-02-31', '2024-03-05')])
              .first
              .code,
          TripIssueCode.invalidDate);
    });
    test('warns about trips before the visa', () {
      expect(
          validateTrips('2022-01-01', [trip('old', '2021-05-01', '2021-05-20')])
              .first
              .code,
          TripIssueCode.beforeVisa);
    });
  });

  group('boundary conditions', () {
    test('same-day and one-night trips cost no days', () {
      expect(
          mergedAwayRanges([
            trip('a', '2024-05-01', '2024-05-01'),
            trip('b', '2024-06-01', '2024-06-02')
          ]),
          isEmpty);
    });
    test('two-week trip deducts 13 days', () {
      final m = mergedAwayRanges([trip('a', '2024-04-01', '2024-04-15')]);
      expect(m[0].$2 - m[0].$1 + 1, 13);
    });
    test('the application day is excluded from the window', () {
      final p = presenceOnDate('2010-01-01', [], '2026-11-25');
      expect(p.windowEndIso, '2026-11-24');
      expect(p.windowStartIso, '2021-11-25');
      expect(p.totalDays, 1826);
    });
  });

  group('future (planned) trips', () {
    test('a planned trip does not stop eligibility today', () {
      final r = findEarliestDate(
          '2021-06-15', [trip('p', '2026-12-01', '2027-06-01')], '2026-11-25');
      expect(r.status, EligibilityStatus.eligibleNow);
      expect(r.atEarliest!.applicationIso, '2026-11-25');
    });
    test('a future trip can delay a later date', () {
      const today = '2025-06-01';
      final base = findEarliestDate('2021-06-15', [], today);
      final planned = findEarliestDate(
          '2021-06-15', [trip('p', '2025-09-01', '2026-01-20')], today);
      expect(base.earliestIso, '2026-02-10');
      expect(toDayNumber(planned.earliestIso!),
          greaterThanOrEqualTo(toDayNumber(base.earliestIso!)));
    });
    test('a trip in the oldest block never helps', () {
      final base = findEarliestDate('2021-06-15', [], '2025-06-01');
      final t = findEarliestDate(
          '2021-06-15', [trip('p', '2021-07-01', '2021-08-01')], '2025-06-01');
      expect(toDayNumber(t.earliestIso!),
          greaterThanOrEqualTo(toDayNumber(base.earliestIso!)));
    });
  });
}
