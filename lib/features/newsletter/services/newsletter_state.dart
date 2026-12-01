import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';

const newsletterStoreKey = 'cnz.newsletter.v1';

/// After someone declines the automatic invitation it stays away for this long, and after [maxDeclines] declines it
/// never returns on its own (the Contact screen can always open the form on request).
const newsletterCooldown = Duration(days: 14);
const maxDeclines = 2;

/// Clock used for the cooldown; tests replace it.
final newsletterClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Whether this device has signed up, and how often and when the person declined the automatic invitation.
/// Mirrors the website (lead-capture.js): "subscribed" is kept for good and an automatic prompt shows at most once per
/// session. The app adds a persistent decline rule: after a decline the invitation waits [newsletterCooldown], and
/// after [maxDeclines] declines it stops.
class NewsletterState {
  const NewsletterState({
    this.subscribed = false,
    this.declines = 0,
    this.lastDeclinedMs,
    this.promptedThisSession = false,
    this.now,
  });
  final bool subscribed;
  final int declines;

  /// Milliseconds since epoch of the latest decline.
  final int? lastDeclinedMs;
  final bool promptedThisSession;

  /// The current time, supplied by the notifier so [canAutoPrompt] is a plain getter.
  final DateTime? now;

  bool get dismissed => declines > 0;

  /// Automatic prompts only: never to a subscriber, twice in one session, during a cooldown or after repeated declines.
  bool get canAutoPrompt {
    if (subscribed || promptedThisSession || declines >= maxDeclines) return false;
    if (declines == 0) return true;
    final last = lastDeclinedMs;
    if (last == null) return false;
    final at = now ?? DateTime.now();
    return at.millisecondsSinceEpoch - last >= newsletterCooldown.inMilliseconds;
  }

  NewsletterState copyWith({bool? subscribed, int? declines, int? lastDeclinedMs, bool? promptedThisSession, DateTime? now}) => NewsletterState(
        subscribed: subscribed ?? this.subscribed,
        declines: declines ?? this.declines,
        lastDeclinedMs: lastDeclinedMs ?? this.lastDeclinedMs,
        promptedThisSession: promptedThisSession ?? this.promptedThisSession,
        now: now ?? this.now,
      );
}

class NewsletterNotifier extends Notifier<NewsletterState> {
  DateTime _now() => ref.read(newsletterClockProvider)();

  @override
  NewsletterState build() {
    final raw = ref.read(sharedPrefsProvider).getString(newsletterStoreKey);
    if (raw == null) return NewsletterState(now: _now());
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      var declines = (j['declines'] as int?) ?? 0;
      var last = j['lastDeclinedMs'] as int?;
      // Data from the first version only had a "dismissed" flag: count it as one decline that happened now.
      if (declines == 0 && j['dismissed'] == true) {
        declines = 1;
        last = _now().millisecondsSinceEpoch;
      }
      return NewsletterState(subscribed: j['subscribed'] == true, declines: declines, lastDeclinedMs: last, now: _now());
    } catch (_) {
      return NewsletterState(now: _now());
    }
  }

  void _save() => ref.read(sharedPrefsProvider).setString(
      newsletterStoreKey, jsonEncode({'subscribed': state.subscribed, 'declines': state.declines, 'lastDeclinedMs': state.lastDeclinedMs}));

  /// The state with the clock re-read, so the cooldown check is current. Does not change the stored state.
  NewsletterState refreshed() => state.copyWith(now: _now());

  void markPrompted() => state = state.copyWith(promptedThisSession: true);

  void markSubscribed() {
    state = state.copyWith(subscribed: true, promptedThisSession: true);
    _save();
  }

  /// "No thanks", closing the invitation, or skipping the optional setup step.
  void markDeclined() {
    state = state.copyWith(declines: state.declines + 1, lastDeclinedMs: _now().millisecondsSinceEpoch, promptedThisSession: true, now: _now());
    _save();
  }
}

final newsletterProvider = NotifierProvider<NewsletterNotifier, NewsletterState>(NewsletterNotifier.new);
