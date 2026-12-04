import 'dart:convert';

import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/newsletter/widgets/newsletter_form.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nothing here reaches the network: the transport is a fake.
void main() {
  const trips = [Trip(id: 't1', departure: '2025-02-01', returned: '2025-02-20')];
  final future = findEarliestDate('2025-01-01', trips, '2026-12-01');

  Future<Map<String, String>> send({required bool tick}) async {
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
    if (tick) c.toggleRemind();
    expect(await c.submit(), isTrue);
    return sent;
  }

  test('unticked: no reminder list and no dates leave the phone', () async {
    final sent = await send(tick: false);
    expect(jsonDecode(sent['lists']!), ['checklist', 'rule_alerts']);
    expect(jsonDecode(sent['extra']!), isEmpty);
  });

  test('ticked: sends the reminder lists, dates and trips without trip ids', () async {
    final sent = await send(tick: true);
    expect(jsonDecode(sent['lists']!), ['checklist', 'rule_alerts', 'reminder', 'eligible_email']);
    expect(jsonDecode(sent['extra']!), {
      'earliest_date': future.earliestIso,
      'residency_date': '2025-01-01',
      'travel_dates': [
        {'departure': '2025-02-01', 'return': '2025-02-20'}
      ],
    });
  });

  test('not offered without a result or when already eligible', () {
    expect(ReminderDetails.from(null, const []), isNull);
    expect(ReminderDetails.from(findEarliestDate('2015-01-01', const [], '2026-12-01'), const []), isNull);
  });
}
