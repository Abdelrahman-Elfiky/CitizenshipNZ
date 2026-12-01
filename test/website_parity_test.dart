import 'dart:convert';
import 'dart:io';

import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/calculator/services/dates.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs the app's engine on the cases in test/fixtures/website_parity.json, whose expected values were produced
/// by the website's own calculation engine (tools/parity/gen_website_parity.js). Every figure must match.
void main() {
  final data = jsonDecode(File('test/fixtures/website_parity.json').readAsStringSync()) as Map<String, dynamic>;
  final cases = (data['cases'] as List).cast<Map<String, dynamic>>();

  test('fixtures are present', () => expect(cases.length, greaterThan(300)));

  test('app engine matches the website engine on every case', () {
    final failures = <String>[];
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final trips = [
        for (var t = 0; t < (c['trips'] as List).length; t++)
          Trip(id: 't$t', departure: (c['trips'] as List)[t]['departure'] as String, returned: (c['trips'] as List)[t]['return'] as String),
      ];
      final e = c['expect'] as Map<String, dynamic>;
      final r = findEarliestDate(c['visa'] as String, trips, c['today'] as String);
      final problems = <String>[];
      if (r.earliestIso != e['earliest']) problems.add('earliest ${r.earliestIso} != ${e['earliest']}');
      if ((r.status == EligibilityStatus.eligibleNow) != e['eligibleNow']) problems.add('eligibleNow ${r.status}');
      if (r.atToday.totalDays != e['totalToday']) problems.add('totalToday ${r.atToday.totalDays} != ${e['totalToday']}');
      if (r.atToday.blocks.map((b) => b.daysPresent).join(',') != (e['blocksToday'] as List).join(',')) {
        problems.add('blocksToday ${r.atToday.blocks.map((b) => b.daysPresent).toList()} != ${e['blocksToday']}');
      }
      final at = r.atEarliest;
      if (at == null) {
        problems.add('no atEarliest');
      } else {
        if (at.totalDays != e['totalAtEarliest']) problems.add('totalAtEarliest ${at.totalDays} != ${e['totalAtEarliest']}');
        if (at.blocks.map((b) => b.daysPresent).join(',') != (e['blocksAtEarliest'] as List).join(',')) {
          problems.add('blocksAtEarliest ${at.blocks.map((b) => b.daysPresent).toList()} != ${e['blocksAtEarliest']}');
        }
      }
      if (problems.isNotEmpty) failures.add('case $i (today ${c['today']}, visa ${c['visa']}, ${trips.length} trips): ${problems.join('; ')}');
    }
    expect(failures, isEmpty, reason: '${failures.length}/${cases.length} differ\n${failures.take(8).join('\n')}');
  });

  test('five-year timeline matches the website: blocks, dates, past days, reason', () {
    final failures = <String>[];
    final reasons = <String>{};
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final raw = c['trips'] as List;
      final trips = [
        for (var t = 0; t < raw.length; t++) Trip(id: 't$t', departure: raw[t]['departure'] as String, returned: raw[t]['return'] as String),
      ];
      final e = c['expect'] as Map<String, dynamic>;
      final tl = c['timeline'] as Map<String, dynamic>;
      final visa = c['visa'] as String, today = c['today'] as String;
      final r = findEarliestDate(visa, trips, today);
      final problems = <String>[];

      final at = presenceTimeline(visa, trips, r.earliestIso!, today);
      final wantAt = (tl['atEarliest'] as List).cast<Map<String, dynamic>>();
      if (at.totalDays != e['totalAtEarliest']) problems.add('total ${at.totalDays}');
      for (var b = 0; b < 5; b++) {
        final got = at.blocks[b], want = wantAt[b];
        final g = '${got.startIso} ${got.endIso} ${got.daysInNZ} ${got.pastDays} ${got.notResidentYet}';
        final w = '${want['start']} ${want['end']} ${want['days']} ${want['past']} ${want['notYet']}';
        if (g != w) problems.add('on-date block $b: $g != $w');
      }
      final now = presenceTimeline(visa, trips, today, today);
      final wantToday = (tl['today'] as List).cast<Map<String, dynamic>>();
      if (now.totalDays != e['totalToday']) problems.add('total today ${now.totalDays}');
      for (var b = 0; b < 5; b++) {
        final got = now.blocks[b], want = wantToday[b];
        final g = '${got.startIso} ${got.endIso} ${got.daysInNZ} ${got.notResidentYet}';
        final w = '${want['start']} ${want['end']} ${want['days']} ${want['notYet']}';
        if (g != w) problems.add('today block $b: $g != $w');
      }
      final reason = timelineReason(visa, trips, r.earliestIso!, r.status == EligibilityStatus.eligibleNow).name;
      reasons.add(reason);
      if (reason != tl['reason']) problems.add('reason $reason != ${tl['reason']}');
      if (problems.isNotEmpty) failures.add('case $i (today $today, visa $visa): ${problems.join('; ')}');
    }
    expect(failures, isEmpty, reason: '${failures.length}/${cases.length} differ\n${failures.take(6).join('\n')}');
    expect(reasons, {'eligibleNow', 'oldestBlock', 'total', 'blocks'}, reason: 'fixtures should exercise every explanation');
  });

  group('timeline edge cases', () {
    test('a trip crossing a block boundary is split exactly, with no day lost or double counted', () {
      // Applying 2026-06-01: blocks run 1 Jun to 31 May. Left 2025-05-20, back 2025-06-10: away 21..., split across 2025-06-01.
      final t = [const Trip(id: 'a', departure: '2025-05-20', returned: '2025-06-10')];
      final tl = presenceTimeline('2015-01-01', t, '2026-06-01', '2026-06-01');
      // away days are 21 May .. 9 June 2025 = 20 days; 12 in the older block (21-31 May = 11, ...) computed directly:
      final newest = tl.blocks.last, older = tl.blocks[3];
      expect(newest.startIso, '2025-06-01');
      expect(newest.daysInNZ, 365 - 9); // 1..9 June away
      expect(older.endIso, '2025-05-31');
      expect(older.daysInNZ, 365 - 11); // 21..31 May away
    });

    test('several trips in one block add up', () {
      final t = [
        const Trip(id: 'a', departure: '2025-07-01', returned: '2025-07-11'),
        const Trip(id: 'b', departure: '2025-09-01', returned: '2025-09-06'),
      ];
      final tl = presenceTimeline('2015-01-01', t, '2026-06-01', '2026-06-01');
      expect(tl.blocks.last.daysInNZ, 365 - 9 - 4);
    });

    test('overlapping trips are counted once (the website would count the overlap twice)', () {
      final t = [
        const Trip(id: 'a', departure: '2025-07-01', returned: '2025-07-11'),
        const Trip(id: 'b', departure: '2025-07-05', returned: '2025-07-15'),
      ];
      final tl = presenceTimeline('2015-01-01', t, '2026-06-01', '2026-06-01');
      expect(tl.blocks.last.daysInNZ, 365 - 13); // 2..14 July
    });

    test('blocks before the residency start are "not resident yet" with 0 days; the first block is cut at the visa date', () {
      final tl = presenceTimeline('2024-09-15', const [], '2026-06-01', '2026-06-01');
      expect(tl.blocks.take(3).every((b) => b.notResidentYet && b.daysInNZ == 0), isTrue);
      expect(tl.blocks[3].notResidentYet, isFalse);
      expect(tl.blocks[3].daysInNZ, 259); // 15 Sep 2024 .. 31 May 2025 inclusive
      expect(tl.blocks[4].daysInNZ, 365);
    });

    test('leap day: the block ends follow the website (29 Feb moves to 1 March)', () {
      final tl = presenceTimeline('2010-01-01', const [], '2024-02-29', '2024-02-29');
      expect(tl.blocks.last.startIso, '2023-03-01');
      expect(tl.blocks.last.endIso, '2024-02-28');
      expect(tl.blocks.last.daysInNZ, 365);
      expect(tl.blocks[3].daysInNZ, 365); // 1 Mar 2022 .. 28 Feb 2023
    });

    test('future days count as "still to come"; days before today are "past"', () {
      // Applying 2026-12-01, today 2026-06-01: 183 days of the newest block lie ahead of today.
      final tl = presenceTimeline('2010-01-01', const [], '2026-12-01', '2026-06-01');
      final b = tl.blocks.last;
      expect(b.daysInNZ, 365);
      expect(b.pastDays + b.futureDays, 365);
      expect(b.pastDays, 365 - 183);
    });

    test('stillNeeded and status follow the website', () {
      const mk = TimelineBlock.new;
      TimelineBlock b(int d, int p, {bool not = false}) => mk(startIso: 'a', endIso: 'b', daysInNZ: d, pastDays: p, notResidentYet: not);
      expect(b(200, 200).stillNeeded, 40);
      expect(b(200, 200).met, isFalse);
      expect(b(300, 100).stillNeeded, 140); // on track: 140 more days still to come
      expect(b(300, 100).met && !b(300, 100).done, isTrue);
      expect(b(300, 250).done, isTrue);
      expect(b(300, 250).stillNeeded, 0);
      expect(b(0, 0, not: true).stillNeeded, 0);
    });
  });

  group('New Zealand date', () {
    test('todayIso follows the Auckland calendar date, not the device zone', () {
      // 11:30 UTC on 30 Nov 2026 is already 1 Dec in NZ (NZDT, UTC+13).
      expect(todayIso(DateTime.utc(2026, 11, 30, 11, 30)), '2026-12-01');
      expect(todayIso(DateTime.utc(2026, 11, 30, 10, 59)), '2026-11-30');
      // NZST (UTC+12) in winter.
      expect(todayIso(DateTime.utc(2026, 7, 1, 12, 0)), '2026-07-02');
      expect(todayIso(DateTime.utc(2026, 7, 1, 11, 59)), '2026-07-01');
    });
    test('daylight saving switches on the right instants', () {
      // 2026: starts Sun 27 Sep 02:00 NZST (Sat 26 Sep 14:00 UTC), ends Sun 5 Apr 03:00 NZDT (Sat 4 Apr 14:00 UTC).
      expect(todayIso(DateTime.utc(2026, 9, 26, 11, 59)), '2026-09-26'); // NZST 23:59
      expect(todayIso(DateTime.utc(2026, 9, 26, 12, 0)), '2026-09-27'); // NZST midnight
      expect(todayIso(DateTime.utc(2026, 9, 26, 14, 0)), '2026-09-27'); // NZDT 03:00, after the switch
      expect(todayIso(DateTime.utc(2026, 4, 4, 10, 59)), '2026-04-04');
      expect(todayIso(DateTime.utc(2026, 4, 4, 11, 0)), '2026-04-05');
      expect(todayIso(DateTime.utc(2026, 4, 4, 11, 59)), '2026-04-05'); // NZDT 00:59 on the 5th
      expect(todayIso(DateTime.utc(2026, 4, 4, 14, 0)), '2026-04-05'); // clocks back: NZST 02:00 on the 5th
    });
  });
}
