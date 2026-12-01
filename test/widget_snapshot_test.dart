import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/widget/widget_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const today = '2026-11-27';

  test('missing information: not onboarded, or no valid residency date', () {
    final res = findEarliestDate('2021-06-15', const <Trip>[], today);
    expect(buildWidgetSnapshot(onboarded: false, result: res, todayIso: today).status, WidgetStatus.missing);
    final s = buildWidgetSnapshot(onboarded: true, result: null, todayIso: today);
    expect(s.status, WidgetStatus.missing);
    expect(s.earliestIso, isNull);
    expect(s.toJson()['status'], 'missing');
  });

  test('pending: carries the engine date, days and progress unchanged', () {
    final res = findEarliestDate('2024-01-10', const <Trip>[], today);
    expect(res.status, EligibilityStatus.eligibleLater);
    final s = buildWidgetSnapshot(onboarded: true, result: res, todayIso: today);
    expect(s.status, WidgetStatus.pending);
    expect(s.earliestIso, res.earliestIso);
    expect(s.visaIso, '2024-01-10');
    expect(s.daysLeft, res.daysUntilEarliest);
    expect(s.progress, eligibilityProgress(res));
    expect(s.progress, inInclusiveRange(0, 1));
    final j = s.toJson();
    expect(j['earliestIso'], res.earliestIso);
    expect(j['daysLeft'], res.daysUntilEarliest);
  });

  test('eligible: positive state, zero days, full progress', () {
    final res = findEarliestDate('2019-01-10', const <Trip>[], today);
    expect(res.status, EligibilityStatus.eligibleNow);
    final s = buildWidgetSnapshot(onboarded: true, result: res, todayIso: today);
    expect(s.status, WidgetStatus.eligible);
    expect(s.daysLeft, 0);
    expect(s.progress, 1);
  });

  test('travel changes the date the widget gets (same engine, no second calculation)', () {
    final base = findEarliestDate('2024-01-10', const <Trip>[], today);
    final withTrip = findEarliestDate('2024-01-10', const [Trip(id: 'a', departure: '2025-01-01', returned: '2025-12-01')], today);
    final a = buildWidgetSnapshot(onboarded: true, result: base, todayIso: today);
    final b = buildWidgetSnapshot(onboarded: true, result: withTrip, todayIso: today);
    expect(b.earliestIso, withTrip.earliestIso);
    expect(a.earliestIso == b.earliestIso, base.earliestIso == withTrip.earliestIso);
  });
}
