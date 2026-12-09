import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/calculator/services/calc_api.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const today = '2026-12-09';
const visa = '2023-02-01';

Map<String, Object?> block(String s, String e, int d, {int? past, bool notYet = false}) =>
    {'start': s, 'end': e, 'days': d, if (past != null) 'past': past, 'notYet': notYet};

/// A response shaped like the live API's (earliest date deliberately differs from the local engine's unless [earliest] is given).
Map<String, Object?> response({String earliest = '2027-09-29', List<Map<String, Object?>>? variants, String today0 = today}) => {
      'ok': true,
      'version': 1,
      'today': today0,
      'residency': visa,
      'earliestDate': earliest,
      'eligibleNow': false,
      'reason': 'oldestBlock',
      'daysUntilEligible': 294,
      'required': {'totalDays': 1350, 'daysPerBlock': 240},
      'totalToday': 1378,
      'blocksToday': [
        block('2021-12-09', '2022-12-08', 0, notYet: true),
        block('2022-12-09', '2023-12-08', 311),
        block('2023-12-09', '2024-12-08', 366),
        block('2024-12-09', '2025-12-08', 336),
        block('2025-12-09', '2026-12-08', 365),
      ],
      'totalAtEarliest': 1672,
      'blocksAtEarliest': [
        block('2022-09-29', '2023-09-28', 240, past: 240),
        block('2023-09-29', '2024-09-28', 366, past: 366),
        block('2024-09-29', '2025-09-28', 336, past: 336),
        block('2025-09-29', '2026-09-28', 365, past: 365),
        block('2026-09-29', '2027-09-28', 365, past: 71),
      ],
      if (variants != null) 'variants': variants,
    };

CalcApi apiReturning(int status, String body, {List<String>? bodies}) => CalcApi(transport: (url, b) async {
      bodies?.add(b);
      return (status: status, body: body);
    });

Trip trip(String id, String d, String r) => Trip(id: id, departure: d, returned: r);

class _Today extends TodayNotifier {
  @override
  String build() => today;
}

Future<ProviderContainer> container(CalcApi api, {SharedPreferences? prefs0, List<Object> trips = const []}) async {
  if (prefs0 == null) {
    SharedPreferences.setMockInitialValues({
      'cnz.calculator.v1': jsonEncode({'visaIso': visa, 'trips': trips}),
    });
  }
  final prefs = prefs0 ?? await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    todayProvider.overrideWith(_Today.new),
    calcApiProvider.overrideWithValue(api),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('CalcApi', () {
    test('success: a good response is parsed', () async {
      final r = await apiReturning(200, jsonEncode(response())).calculate('{}', today);
      expect(r, isNotNull);
      expect(r!.earliestIso, '2027-09-29');
      expect(r.blocksAtEarliest.length, 5);
      expect(r.blocksAtEarliest.last.past, 71);
    });

    test('timeout: no answer within the limit falls back (null)', () async {
      final api = CalcApi(timeout: const Duration(milliseconds: 50), transport: (_, __) => Completer<({int status, String body})>().future);
      expect(await api.calculate('{}', today), isNull);
    });

    test('server error 500 falls back', () async {
      expect(await apiReturning(500, '{"ok":false,"error":"x"}').calculate('{}', today), isNull);
    });

    test('malformed JSON falls back', () async {
      expect(await apiReturning(200, '{not json').calculate('{}', today), isNull);
      expect(await apiReturning(200, '<html>maintenance</html>').calculate('{}', today), isNull);
    });

    test('a response that fails the checks falls back (4 blocks, bad date, different NZ day)', () async {
      final four = response()..['blocksToday'] = (response()['blocksToday'] as List).take(4).toList();
      expect(await apiReturning(200, jsonEncode(four)).calculate('{}', today), isNull);
      expect(await apiReturning(200, jsonEncode(response(earliest: '2027-13-40'))).calculate('{}', today), isNull);
      expect(await apiReturning(200, jsonEncode(response(today0: '2026-12-08'))).calculate('{}', today), isNull);
    });

    test('offline: a socket error falls back', () async {
      final api = CalcApi(transport: (_, __) async => throw const SocketException('offline'));
      expect(await api.calculate('{}', today), isNull);
    });

    test('request holds only residency, trips and variants', () {
      final req = calcRequestBody(visa, [trip('secret-id', '2025-06-01', '2025-07-01'), trip('bad', '2025-07-05', '2025-07-01')],
          variants: [(id: 'v', skip: const [0], add: [trip('also-secret', '2027-03-01', '2027-04-01')])])!;
      final j = jsonDecode(req.body) as Map;
      expect(j.keys.toSet(), {'residency', 'trips', 'variants'});
      expect((j['trips'] as List).single, {'departure': '2025-06-01', 'return': '2025-07-01'});
      expect(req.body.contains('secret'), isFalse);
      expect(req.sent.length, 1);
    });
  });

  group('results', () {
    CalcApi offlineApi() => CalcApi(transport: (_, __) async => throw const SocketException('offline'));

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

    test('first time, offline: no result at all (needs connection), nothing saved', () async {
      final c = await container(offlineApi());
      c.listen(calcViewProvider, (_, __) {});
      await settle();
      final v = c.read(calcViewProvider);
      expect(v.status, CalcStatus.needsConnection);
      expect(v.result, isNull);
      expect(c.read(eligibilityProvider), isNull);
      expect(c.read(sharedPrefsProvider).getString('cnz.results.v1'), isNull);
    });

    test('first time, online: the first calculation succeeds and is saved', () async {
      calcMismatchLog.clear();
      final c = await container(apiReturning(200, jsonEncode(response(earliest: '2027-10-05'))));
      c.listen(calcViewProvider, (_, __) {});
      expect(c.read(calcViewProvider).status, CalcStatus.checking);
      await settle();
      final v = c.read(calcViewProvider);
      expect(v.status, CalcStatus.online);
      expect(v.result!.earliestIso, '2027-10-05');
      expect(calcMismatchLog.any((m) => m.contains('earliest')), isTrue);
      await settle();
      expect(c.read(sharedPrefsProvider).getString('cnz.results.v1'), contains('2027-10-05'));
    });

    test('returning user, offline (also after a restart): the saved result is shown and a failure never overwrites it', () async {
      final first = await container(apiReturning(200, jsonEncode(response())));
      first.listen(calcViewProvider, (_, __) {});
      await settle();
      await settle();
      final prefs = first.read(sharedPrefsProvider);
      final savedText = prefs.getString('cnz.results.v1');
      expect(savedText, isNotNull);
      first.dispose();
      // "restart" with no connection, same stored data
      final c = await container(offlineApi(), prefs0: prefs);
      c.listen(calcViewProvider, (_, __) {});
      await settle();
      final v = c.read(calcViewProvider);
      expect(v.status, CalcStatus.saved);
      expect(v.stale, isFalse);
      expect(v.savedAtIso, today);
      expect(v.result!.earliestIso, '2027-09-29');
      expect(v.result!.api, isNotNull);
      expect(prefs.getString('cnz.results.v1'), savedText);
    });

    test('returning user who changed trips offline: the old saved result stays, marked stale, and is not replaced', () async {
      final first = await container(apiReturning(200, jsonEncode(response())));
      first.listen(calcViewProvider, (_, __) {});
      await settle();
      await settle();
      final prefs = first.read(sharedPrefsProvider);
      final savedText = prefs.getString('cnz.results.v1');
      first.dispose();
      final stored = jsonDecode(prefs.getString('cnz.entries.v1')!) as Map<String, dynamic>;
      (stored['entries'] as List).first['trips'] = [trip('n', '2026-01-01', '2026-02-01').toJson()];
      prefs.setString('cnz.entries.v1', jsonEncode(stored));
      final c = await container(offlineApi(), prefs0: prefs);
      c.listen(calcViewProvider, (_, __) {});
      await settle();
      final v = c.read(calcViewProvider);
      expect(v.status, CalcStatus.saved);
      expect(v.stale, isTrue);
      expect(prefs.getString('cnz.results.v1'), savedText);
    });

    test('retrying after connectivity returns gives a fresh online result', () async {
      var online = false;
      final api = CalcApi(transport: (_, __) async {
        if (!online) throw const SocketException('offline');
        return (status: 200, body: jsonEncode(response()));
      });
      final c = await container(api);
      c.listen(calcViewProvider, (_, __) {});
      await settle();
      expect(c.read(calcViewProvider).status, CalcStatus.needsConnection);
      online = true;
      final k = selectedApiRequestOf(c.read(calculatorProvider), c.read(todayProvider), api)!;
      c.invalidate(apiCalcProvider(k));
      await settle();
      expect(c.read(calcViewProvider).status, CalcStatus.online);
    });

    test('variants: trip impact comes from one request with an "add" variant', () async {
      final bodies = <String>[];
      final json = response(variants: [
        {'id': 'with', 'ok': true, 'earliestDate': '2027-10-09', 'eligibleNow': false, 'daysUntilEligible': 304}
      ]);
      final impact = await impactOfTripViaApi(apiReturning(200, jsonEncode(json), bodies: bodies), visa, const [],
          trip('x', '2027-03-01', '2027-04-01'), today);
      expect(impact!.without, '2027-09-29');
      expect(impact.withTrip, '2027-10-09');
      expect(impact.deltaDays, 10);
      expect(bodies.length, 1);
      expect(jsonDecode(bodies.single)['variants'][0]['add'], isNotEmpty);
    });

    test('variants: the planner asks for "skip" variants, and a variant with no date is null', () async {
      final all = [trip('a', '2025-01-01', '2025-01-10'), trip('b', '2027-03-01', '2027-04-01')];
      final req = plannerRequest(visa, all, [all[1]])!;
      final v = (jsonDecode(req.body)['variants'] as List).cast<Map>();
      expect(v.map((e) => e['id']), ['base', 'x1']);
      expect(v.every((e) => e['skip'] != null), isTrue);
      final json = response(variants: [
        {'id': 'base', 'ok': true, 'earliestDate': '2027-09-20', 'eligibleNow': false, 'daysUntilEligible': 285},
        {'id': 'x1', 'ok': false},
      ]);
      final p = plannerFromApi((await apiReturning(200, jsonEncode(json)).calculate(req.body, today))!, req.index)!;
      expect(p.baseline, '2027-09-20');
      expect(p.without['b'], isNull);
      expect(p.withAll, '2027-09-29');
    });

    test('variants fallback: an API failure leaves the local impact', () async {
      final r = await impactOfTripViaApi(apiReturning(500, '{}'), visa, const [], trip('x', '2027-03-01', '2027-04-01'), today);
      expect(r, isNull);
      expect(impactOfTrip(visa, const [], trip('x', '2027-03-01', '2027-04-01'), today).without, isNotNull);
    });
  });
}
