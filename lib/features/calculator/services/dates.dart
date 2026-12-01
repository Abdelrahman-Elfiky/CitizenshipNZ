/// Calendar-day utilities. Dates are ISO strings ("YYYY-MM-DD") converted to integer
/// day numbers (days since 1970-01-01, UTC) so no time zone or DST arithmetic is involved.
library;

const int msPerDay = 86400000;

final RegExp _isoRe = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

bool isValidIsoDate(String iso) {
  final m = _isoRe.firstMatch(iso);
  if (m == null) return false;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  final dt = DateTime.utc(y, mo, d);
  return dt.year == y && dt.month == mo && dt.day == d;
}

int toDayNumber(String iso) {
  if (!isValidIsoDate(iso)) throw FormatException('Invalid ISO date: $iso');
  final m = _isoRe.firstMatch(iso)!;
  return DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!))
          .millisecondsSinceEpoch ~/
      msPerDay;
}

String fromDayNumber(int n) {
  final d = DateTime.fromMillisecondsSinceEpoch(n * msPerDay, isUtc: true);
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

bool isLeapYear(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// Same calendar day [years] away; 29 February becomes 1 March in a non-leap target year.
/// This matches the website's calculator (JavaScript `setUTCFullYear` rolls 29 Feb over to 1 March).
int addYears(int dayNumber, int years) {
  final d =
      DateTime.fromMillisecondsSinceEpoch(dayNumber * msPerDay, isUtc: true);
  final y = d.year + years;
  var month = d.month, day = d.day;
  if (month == 2 && day == 29 && !isLeapYear(y)) {
    month = 3;
    day = 1;
  }
  return DateTime.utc(y, month, day).millisecondsSinceEpoch ~/ msPerDay;
}

int addMonths(int dayNumber, int months) {
  final d =
      DateTime.fromMillisecondsSinceEpoch(dayNumber * msPerDay, isUtc: true);
  final total = d.year * 12 + (d.month - 1) + months;
  final y = total ~/ 12, mo = total % 12;
  final last = DateTime.utc(y, mo + 2, 0).day;
  return DateTime.utc(y, mo + 1, d.day < last ? d.day : last)
          .millisecondsSinceEpoch ~/
      msPerDay;
}

String dateToIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Midnight UTC on the last / first Sunday of the month.
DateTime _lastSundayUtc(int year, int month) {
  var d = DateTime.utc(year, month + 1, 0);
  while (d.weekday != DateTime.sunday) {
    d = d.subtract(const Duration(days: 1));
  }
  return d;
}

DateTime _firstSundayUtc(int year, int month) {
  var d = DateTime.utc(year, month, 1);
  while (d.weekday != DateTime.sunday) {
    d = d.add(const Duration(days: 1));
  }
  return d;
}

/// Wall-clock date and time in New Zealand (Pacific/Auckland) for the instant [now], returned as a UTC
/// DateTime whose fields are the New Zealand clock. NZST is UTC+12; NZDT (UTC+13) runs from 02:00 NZST on the
/// last Sunday in September to 03:00 NZDT on the first Sunday in April; both switches happen at 14:00 UTC on the
/// Saturday before that Sunday.
DateTime nzWallClock([DateTime? now]) {
  final u = (now ?? DateTime.now()).toUtc();
  bool dst(int year) {
    final start = _lastSundayUtc(year, 9).subtract(const Duration(hours: 10));
    final end = _firstSundayUtc(year, 4).subtract(const Duration(hours: 10));
    return !u.isBefore(start) || u.isBefore(end);
  }

  // dst() is evaluated for the year of the instant: DST is on before the April switch and from the September one.
  return u.add(Duration(hours: dst(u.year) ? 13 : 12));
}

/// Today's date in New Zealand (ISO), whatever time zone the device is in. The website's calculator counts from
/// New Zealand's date, so the app does the same and both always agree.
String todayIso([DateTime? now]) => dateToIso(nzWallClock(now));

DateTime isoToLocalDate(String iso) {
  final m = _isoRe.firstMatch(iso);
  if (m == null) return DateTime.now();
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), 12);
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];

String formatLong(String iso) {
  final m = _isoRe.firstMatch(iso);
  if (m == null) return iso;
  return '${int.parse(m[3]!)} ${_months[int.parse(m[2]!) - 1]} ${m[1]}';
}

String formatShort(String iso) {
  final m = _isoRe.firstMatch(iso);
  if (m == null) return iso;
  return '${int.parse(m[3]!)} ${_months[int.parse(m[2]!) - 1].substring(0, 3)} ${m[1]}';
}

int daysBetween(String a, String b) => toDayNumber(b) - toDayNumber(a);

/// "5 months and 20 days" style span between two dates.
String humanizeSpan(String fromIso, String toIso) {
  final f = toDayNumber(fromIso), t = toDayNumber(toIso);
  if (t <= f) return 'today';
  final total = t - f;
  if (total < 62) return '$total day${total == 1 ? '' : 's'}';
  var months = 0;
  var cursor = f;
  while (true) {
    final next = addMonths(f, months + 1);
    if (next > t) break;
    months++;
    cursor = next;
  }
  final days = t - cursor;
  final y = months ~/ 12, mo = months % 12;
  final parts = <String>[];
  if (y > 0) parts.add('$y year${y == 1 ? '' : 's'}');
  if (mo > 0) parts.add('$mo month${mo == 1 ? '' : 's'}');
  if (days > 0 && y == 0) parts.add('$days day${days == 1 ? '' : 's'}');
  return parts.isEmpty ? '$total days' : parts.join(' and ');
}

/// 1765 -> "1,765".
String formatCount(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
