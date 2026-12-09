import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/constants/site.dart';
import '../models/api_calc.dart';
import '../models/presence.dart';
import 'dates.dart';

/// Client for the website's calculator (`POST /api/calculate.php`). It is only ever an upgrade: every caller shows the
/// local engine's answer first and swaps in this one if it arrives and passes the checks. Any failure (offline,
/// timeout, non-200, bad JSON, a response that fails [ApiCalc.parse]) returns null and is never shown to the user.
///
/// Privacy: the body holds the residency date and the trips' dates and nothing else. It is never logged.
typedef CalcTransport = Future<({int status, String body})> Function(Uri url, String jsonBody);

const maxApiTrips = 100;
const maxApiVariants = 20;

/// Diagnostics for answers that differ between the website and the on-device engine (debug builds print them).
final List<String> calcMismatchLog = [];

void recordCalcMismatch(String what) {
  if (calcMismatchLog.length < 50) calcMismatchLog.add(what);
  if (kDebugMode) debugPrint('calculator mismatch (API shown): $what');
}

Future<({int status, String body})> _httpPost(Uri url, String jsonBody) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final req = await client.postUrl(url);
    final bytes = utf8.encode(jsonBody);
    req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
    req.headers.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    return (status: res.statusCode, body: body);
  } finally {
    client.close(force: true);
  }
}

class CalcApi {
  CalcApi({CalcTransport? transport, this.timeout = const Duration(seconds: 5), bool? enabled})
      : _transport = transport ?? _httpPost,
        // `flutter test` sets FLUTTER_TEST: never reach the network from a test unless a transport is given.
        enabled = enabled ?? (transport != null || !Platform.environment.containsKey('FLUTTER_TEST'));

  final CalcTransport _transport;
  final Duration timeout;
  final bool enabled;

  static final Uri endpoint = Uri.parse('${Site.baseUrl}/api/calculate.php');

  /// Sends [body] (already built by [calcRequestBody]) and returns the checked answer, or null on any failure.
  /// [todayIso] is our own NZ date: if the server's differs (a midnight edge) the answer is not used.
  Future<ApiCalc?> calculate(String body, String todayIso) async {
    if (!enabled) return null;
    try {
      final res = await _transport(endpoint, body).timeout(timeout);
      if (res.status != 200) return null;
      final calc = ApiCalc.parse(jsonDecode(res.body));
      if (calc.todayIso != todayIso) return null;
      return calc;
    } on Object {
      return null;
    }
  }
}

/// The request body: residency and trips only (no ids, no email, no device data). Trips the engine would ignore
/// (invalid dates, return before departure) are left out, so indexes in [variants] refer to the returned list.
/// Returns null when the API cannot take it (invalid residency, more than 100 trips, more than 20 variants).
({String body, List<Trip> sent})? calcRequestBody(String visaIso, List<Trip> trips,
    {List<({String id, List<int> skip, List<Trip> add})> variants = const []}) {
  if (!isValidIsoDate(visaIso)) return null;
  final sent = [
    for (final t in trips)
      if (isValidIsoDate(t.departure) && isValidIsoDate(t.returned) && toDayNumber(t.returned) >= toDayNumber(t.departure)) t
  ];
  if (sent.length > maxApiTrips || variants.length > maxApiVariants) return null;
  Map<String, String> pair(Trip t) => {'departure': t.departure, 'return': t.returned};
  final map = <String, Object?>{
    'residency': visaIso,
    'trips': [for (final t in sent) pair(t)],
    if (variants.isNotEmpty)
      'variants': [
        for (final v in variants)
          {'id': v.id, if (v.skip.isNotEmpty) 'skip': v.skip, if (v.add.isNotEmpty) 'add': [for (final t in v.add) pair(t)]}
      ],
  };
  return (body: jsonEncode(map), sent: sent);
}

/// Maps the API's `reason` to the timeline wording.
TimelineReason timelineReasonFromApi(String reason) => switch (reason) {
      'eligibleNow' => TimelineReason.eligibleNow,
      'oldestBlock' => TimelineReason.oldestBlock,
      'total' => TimelineReason.total,
      _ => TimelineReason.blocks,
    };
