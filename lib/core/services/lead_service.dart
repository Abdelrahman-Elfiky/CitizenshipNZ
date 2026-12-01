import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../constants/site.dart';

/// Client for the website's email sign-up endpoint (`/save_lead.php`, see lead-capture.js on the website).
/// The website is the single backend: it stores the address, applies its duplicate / bounce handling and
/// sends the confirmation emails. No keys or credentials are involved, so none live in the app.
///
/// Nothing in the app calls this yet: the current screens only link out to the newsletter site, and the
/// optional email entered in onboarding or the profile stays on the device. A sign-up control needs a new
/// visible UI and the user's explicit consent, so it is documented in docs/WEBSITE_PARITY.md, not added here.

/// Lists the endpoint accepts (it rejects anything else).
const allowedLeadLists = {
  'across_the_ditch',
  'citizenship_updates',
  'checklist',
  'reminder',
  'eligible_email',
  'rule_alerts',
};

/// Source the endpoint requires, and the placement name that tells the website the sign-up came from the app.
const leadSource = 'citizenshipnz';
const appLeadPlacement = 'mobile_app';

enum LeadOutcome { saved, invalidInput, rejected, unavailable }

class LeadResult {
  const LeadResult(this.outcome, this.message);
  final LeadOutcome outcome;
  final String message;
  bool get ok => outcome == LeadOutcome.saved;
}

/// Posts a form body and returns the response status and text. Replaceable so tests never reach the network.
typedef LeadTransport = Future<({int status, String body})> Function(
    Uri url, Map<String, String> fields);

final RegExp _emailRe = RegExp(
    r"^[A-Za-z0-9.!#$%&*+/=?^_`{|}~'-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$");

/// Rejects typos before a request is made; the server stays the authority (PHP FILTER_VALIDATE_EMAIL).
bool isValidLeadEmail(String email) {
  if (email.length > 254 || !_emailRe.hasMatch(email) || email.contains('..')) {
    return false;
  }
  final local = email.split('@').first;
  return !local.startsWith('.') && !local.endsWith('.');
}

Future<({int status, String body})> _httpPost(
    Uri url, Map<String, String> fields) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.postUrl(url);
    req.headers.contentType =
        ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    req.write(fields.entries
        .map((e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&'));
    final res = await req.close().timeout(const Duration(seconds: 20));
    final body = await res.transform(utf8.decoder).join();
    return (status: res.statusCode, body: body);
  } finally {
    client.close(force: true);
  }
}

/// Submits a sign-up exactly as the website's forms do. [lists] is what the person explicitly agreed to
/// (it must not be empty). Returns [LeadOutcome.saved] only when the server confirms with `success: true`;
/// a network error, non-200 status or a refusal never reports success.
Future<LeadResult> submitLead({
  required String email,
  required List<String> lists,
  String placement = appLeadPlacement,
  Map<String, Object?> extra = const {},
  LeadTransport? transport,
}) async {
  final address = email.trim().toLowerCase();
  if (!isValidLeadEmail(address)) {
    return const LeadResult(
        LeadOutcome.invalidInput, 'Please enter a valid email address.');
  }
  if (lists.isEmpty ||
      lists.any((l) => !allowedLeadLists.contains(l)) ||
      !RegExp(r'^[a-z_]{1,64}$').hasMatch(placement)) {
    return const LeadResult(LeadOutcome.invalidInput, 'Invalid request.');
  }
  final fields = {
    'email': address,
    'newsletter': lists.contains('across_the_ditch') ? 'across_the_ditch' : '',
    'source': leadSource,
    'placement': placement,
    'lists': jsonEncode(lists),
    'extra': jsonEncode(extra),
  };
  const down = LeadResult(LeadOutcome.unavailable, 'No connection. Please try again.');
  try {
    final res = await (transport ?? _httpPost)(
        Uri.parse('${Site.baseUrl}/save_lead.php'), fields);
    if (res.status != 200) {
      return const LeadResult(LeadOutcome.unavailable,
          'Sign-up is temporarily unavailable. Please try again shortly.');
    }
    final j = jsonDecode(res.body);
    if (j is Map && j['success'] == true) {
      return const LeadResult(LeadOutcome.saved, 'Saved.');
    }
    final msg = j is Map && j['message'] is String
        ? j['message'] as String
        : 'Could not save your request. Please try again.';
    return LeadResult(LeadOutcome.rejected, msg);
  } on TimeoutException {
    return down;
  } on SocketException {
    return down;
  } on HandshakeException {
    return down;
  } on FormatException {
    return const LeadResult(LeadOutcome.unavailable,
        'Could not save your request. Please try again.');
  } on Exception {
    // HttpException, TLS or any other transport failure: never success, never an unhandled error.
    return down;
  }
}
