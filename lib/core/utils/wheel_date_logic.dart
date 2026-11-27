/// Pure date-wheel rules: month lengths, leap years and min/max bounds. No UI, no business rules beyond
/// "the result is always a real calendar date inside [min, max]".
library;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

class WheelDate {
  const WheelDate(this.year, this.month, this.day);
  final int year;
  final int month;
  final int day;

  DateTime toDateTime() => DateTime(year, month, day, 12);

  @override
  bool operator ==(Object other) => other is WheelDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year-$month-$day';
}

/// First and last selectable month for [year].
({int lo, int hi}) monthRange(int year, DateTime min, DateTime max) => (lo: year == min.year ? min.month : 1, hi: year == max.year ? max.month : 12);

/// First and last selectable day for [year]/[month].
({int lo, int hi}) dayRange(int year, int month, DateTime min, DateTime max) {
  final lo = (year == min.year && month == min.month) ? min.day : 1;
  var hi = daysInMonth(year, month);
  if (year == max.year && month == max.month && max.day < hi) hi = max.day;
  return (lo: lo, hi: hi);
}

int _clamp(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

/// Snaps any year/month/day combination to the nearest valid date within [min, max]:
/// 31 April becomes 30 April, 29 Feb 2023 becomes 28 Feb 2023, and anything outside the bounds is pulled in.
WheelDate normalizeWheelDate(int year, int month, int day, {required DateTime min, required DateTime max}) {
  // A date that is outside the bounds snaps to the bound itself (e.g. a future date becomes the latest allowed day).
  final real = DateTime(year, month, day < daysInMonth(year, month) ? day : daysInMonth(year, month));
  final lo = DateTime(min.year, min.month, min.day), hi = DateTime(max.year, max.month, max.day);
  if (real.isAfter(hi)) return WheelDate(hi.year, hi.month, hi.day);
  if (real.isBefore(lo)) return WheelDate(lo.year, lo.month, lo.day);
  final y = _clamp(year, min.year, max.year);
  final mr = monthRange(y, min, max);
  final m = _clamp(month, mr.lo, mr.hi);
  final dr = dayRange(y, m, min, max);
  final d = _clamp(day, dr.lo, dr.hi);
  return WheelDate(y, m, d);
}

/// Whether a specific wheel value is selectable given the other two wheels' current values.
bool isDayAllowed(int year, int month, int day, DateTime min, DateTime max) {
  final r = dayRange(year, month, min, max);
  return day >= r.lo && day <= r.hi;
}

bool isMonthAllowed(int year, int month, DateTime min, DateTime max) {
  final r = monthRange(year, min, max);
  return month >= r.lo && month <= r.hi;
}
