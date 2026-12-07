import 'dart:convert';

import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_form.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nothing here reaches the network: the transport is a fake.
void main() {
  const trips = [Trip(id: 't1', departure: '2025-02-01', returned: '2025-02-20')];
  final future = findEarliestDate('2025-01-01', trips, '2026-12-01');

  Future<Map<String, String>> send({required bool atd}) async {
    late Map<String, String> sent;
    final c = NewsletterFormController(
      prefillEmail: 'a@b.co',
      placement: placementContact,
      reminder: ReminderDetails.from(future, trips),
      transport: (u, f) async {
        sent = f;
        return (status: 200, body: '{"success":true}');
      },
    );
    addTearDown(c.dispose);
    if (atd) c.toggleAtd();
    expect(await c.submit(), isTrue);
    return sent;
  }

  test('the reminders are always included, with the dates and trips (no trip ids)', () async {
    final sent = await send(atd: false);
    expect(jsonDecode(sent['lists']!), ['reminder', 'eligible_email', 'citizenship_updates']);
    expect(sent['newsletter'], '');
    expect(jsonDecode(sent['extra']!), {
      'earliest_date': future.earliestIso,
      'eligible_now': false,
      'residency_date': '2025-01-01',
      'travel_dates': [
        {'departure': '2025-02-01', 'return': '2025-02-20'}
      ],
    });
  });

  test('Across The Ditch is added only when ticked', () async {
    final sent = await send(atd: true);
    expect(jsonDecode(sent['lists']!), ['reminder', 'eligible_email', 'citizenship_updates', 'across_the_ditch']);
    expect(sent['newsletter'], 'across_the_ditch');
  });

  test('close to the date there is no "before" reminder, as on the website', () {
    List<String> lists(int days) => ReminderDetails(earliestIso: '2027-01-01', residencyIso: '2022-01-01', trips: const [], daysToGo: days).lists;
    expect(lists(9), contains('reminder'));
    expect(lists(8), ['eligible_email', 'citizenship_updates']);
  });

  test('not offered without a result or when already eligible', () {
    expect(ReminderDetails.from(null, const []), isNull);
    expect(ReminderDetails.from(findEarliestDate('2015-01-01', const [], '2026-12-01'), const []), isNull);
  });
}
