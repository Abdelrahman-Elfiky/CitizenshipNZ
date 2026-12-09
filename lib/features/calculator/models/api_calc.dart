import '../services/dates.dart';

/// One of the five 12-month blocks the website's calculator API returns (oldest first).
class ApiBlock {
  const ApiBlock({required this.startIso, required this.endIso, required this.days, required this.past, required this.notYet});
  final String startIso;
  final String endIso;
  final int days;

  /// Days already behind the person. The API sends it for `blocksAtEarliest` only; elsewhere it equals [days].
  final int past;
  final bool notYet;
}

/// A what-if result (a trip left out or added).
class ApiVariant {
  const ApiVariant({required this.ok, this.earliestIso, this.eligibleNow = false, this.daysUntil});
  final bool ok;
  final String? earliestIso;
  final bool eligibleNow;
  final int? daysUntil;
}

/// A checked response from `POST /api/calculate.php`. Built only by [ApiCalc.parse], which throws
/// [FormatException] for anything that does not look right, so a bad response can never reach the screens.
class ApiCalc {
  const ApiCalc({
    required this.todayIso,
    required this.visaIso,
    required this.earliestIso,
    required this.eligibleNow,
    required this.reason,
    required this.daysUntil,
    required this.totalToday,
    required this.totalAtEarliest,
    required this.blocksToday,
    required this.blocksAtEarliest,
    required this.variants,
    required this.raw,
  });
  final String todayIso;
  final String visaIso;
  final String? earliestIso;
  final bool eligibleNow;
  final String reason;
  final int? daysUntil;
  final int totalToday;
  final int totalAtEarliest;
  final List<ApiBlock> blocksToday;
  final List<ApiBlock> blocksAtEarliest;
  final Map<String, ApiVariant> variants;

  /// The validated response exactly as received (stored so the last good result survives a restart).
  final Map<String, Object?> raw;

  /// This saved answer brought up to [todayIso] with plain date subtraction: the countdown and eligible-now flag move
  /// with the calendar, nothing else is recalculated.
  ApiCalc asOf(String todayIso) {
    final e = toDayNumber(earliestIso!);
    final t = toDayNumber(todayIso);
    final now = eligibleNow || t >= e;
    return ApiCalc(
      todayIso: todayIso,
      visaIso: visaIso,
      earliestIso: earliestIso,
      eligibleNow: now,
      reason: reason,
      daysUntil: now ? 0 : e - t,
      totalToday: totalToday,
      totalAtEarliest: totalAtEarliest,
      blocksToday: blocksToday,
      blocksAtEarliest: blocksAtEarliest,
      variants: variants,
      raw: raw,
    );
  }

  static Never _bad(String why) => throw FormatException('calculator response: $why');

  static String _date(Object? v, String what) {
    if (v is! String || !isValidIsoDate(v)) _bad(what);
    return v;
  }

  static int _int(Object? v, String what) {
    if (v is! int) _bad(what);
    return v;
  }

  static List<ApiBlock> _blocks(Object? v, String what) {
    if (v is! List || v.length != 5) _bad('$what must have 5 blocks');
    return [
      for (final b in v)
        if (b is Map)
          ApiBlock(
            startIso: _date(b['start'], '$what start'),
            endIso: _date(b['end'], '$what end'),
            days: _int(b['days'], '$what days'),
            past: b['past'] == null ? _int(b['days'], '$what days') : _int(b['past'], '$what past'),
            notYet: b['notYet'] == true,
          )
        else
          _bad('$what block'),
    ];
  }

  factory ApiCalc.parse(Object? json) {
    if (json is! Map || json['ok'] != true) _bad('not ok');
    final eligibleNow = json['eligibleNow'];
    if (eligibleNow is! bool) _bad('eligibleNow');
    final earliestRaw = json['earliestDate'];
    final earliest = earliestRaw == null ? null : _date(earliestRaw, 'earliestDate');
    if (earliest == null) _bad('no earliest date');
    final reason = json['reason'];
    if (reason is! String || !const {'eligibleNow', 'oldestBlock', 'total', 'blocks'}.contains(reason)) _bad('reason');
    final variants = <String, ApiVariant>{};
    final rawVariants = json['variants'];
    if (rawVariants is List) {
      for (final v in rawVariants) {
        if (v is! Map || v['id'] is! String) _bad('variant');
        final ok = v['ok'] == true;
        variants[v['id'] as String] = ApiVariant(
          ok: ok,
          earliestIso: ok ? _date(v['earliestDate'], 'variant date') : null,
          eligibleNow: v['eligibleNow'] == true,
          daysUntil: ok && v['daysUntilEligible'] is int ? v['daysUntilEligible'] as int : null,
        );
      }
    }
    return ApiCalc(
      todayIso: _date(json['today'], 'today'),
      visaIso: _date(json['residency'], 'residency'),
      earliestIso: earliest,
      eligibleNow: eligibleNow,
      reason: reason,
      daysUntil: json['daysUntilEligible'] is int ? json['daysUntilEligible'] as int : null,
      totalToday: _int(json['totalToday'], 'totalToday'),
      totalAtEarliest: _int(json['totalAtEarliest'], 'totalAtEarliest'),
      blocksToday: _blocks(json['blocksToday'], 'blocksToday'),
      blocksAtEarliest: _blocks(json['blocksAtEarliest'], 'blocksAtEarliest'),
      variants: variants,
      raw: Map<String, Object?>.from(json),
    );
  }
}
