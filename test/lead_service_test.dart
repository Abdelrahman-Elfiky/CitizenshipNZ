import 'dart:convert';
import 'dart:io';

import 'package:citizenshipnz/core/services/lead_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, String>? sent;
  Uri? url;
  LeadTransport reply(int status, Object body) => (u, f) async {
        url = u;
        sent = f;
        return (status: status, body: body is String ? body : jsonEncode(body));
      };

  setUp(() {
    sent = null;
    url = null;
  });

  test('posts the website contract to /save_lead.php', () async {
    final r = await submitLead(
        email: '  Person@Example.com ',
        lists: ['citizenship_updates', 'across_the_ditch'],
        extra: {'eligible_now': false},
        transport: reply(200, {'success': true, 'message': 'Saved.'}));
    expect(r.ok, isTrue);
    expect(url.toString(), 'https://citizenshipnz.com/save_lead.php');
    expect(sent!['email'], 'person@example.com');
    expect(sent!['source'], 'citizenshipnz');
    expect(sent!['newsletter'], 'across_the_ditch');
    expect(sent!['placement'], 'mobile_app');
    expect(jsonDecode(sent!['lists']!), ['citizenship_updates', 'across_the_ditch']);
    expect(jsonDecode(sent!['extra']!), {'eligible_now': false});
  });

  test('newsletter field is empty unless across_the_ditch was chosen', () async {
    await submitLead(email: 'a@b.co', lists: ['checklist'], transport: reply(200, {'success': true}));
    expect(sent!['newsletter'], '');
  });

  test('invalid email or lists never reach the network', () async {
    for (final bad in ['', 'x', 'a@b', 'a b@c.com', 'a@@c.com', '.a@c.com', 'a..b@c.com']) {
      final r = await submitLead(email: bad, lists: ['checklist'], transport: reply(200, {'success': true}));
      expect(r.outcome, LeadOutcome.invalidInput, reason: bad);
    }
    expect((await submitLead(email: 'a@b.co', lists: [], transport: reply(200, {'success': true}))).outcome, LeadOutcome.invalidInput);
    expect((await submitLead(email: 'a@b.co', lists: ['marketing'], transport: reply(200, {'success': true}))).outcome, LeadOutcome.invalidInput);
    expect((await submitLead(email: 'a@b.co', lists: ['checklist'], placement: 'Bad Place!', transport: reply(200, {'success': true}))).outcome, LeadOutcome.invalidInput);
    expect(sent, isNull);
  });

  test('a refusal, bad status, bad body or network failure is never reported as success', () async {
    var r = await submitLead(email: 'a@b.co', lists: ['checklist'], transport: reply(200, {'success': false, 'message': 'Check your email address.'}));
    expect(r.outcome, LeadOutcome.rejected);
    expect(r.message, 'Check your email address.');
    r = await submitLead(email: 'a@b.co', lists: ['checklist'], transport: reply(429, 'slow down'));
    expect(r.outcome, LeadOutcome.unavailable);
    r = await submitLead(email: 'a@b.co', lists: ['checklist'], transport: reply(200, 'not json'));
    expect(r.ok, isFalse);
    r = await submitLead(email: 'a@b.co', lists: ['checklist'], transport: (_, __) async => throw const SocketException('offline'));
    expect(r.outcome, LeadOutcome.unavailable);
  });
}
