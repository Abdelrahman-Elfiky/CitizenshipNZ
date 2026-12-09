import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../models/api_calc.dart';
import '../models/presence.dart';

const savedResultsKey = 'cnz.results.v1';

/// The last successful website answer for an entry, with the exact request it answered. Kept on the device so a
/// returning person still sees it offline. A failed attempt never touches it.
class SavedResult {
  const SavedResult({required this.body, required this.api});
  final String body;
  final ApiCalc api;

  String get savedAtIso => api.todayIso;

  Map<String, Object?> toJson() => {'body': body, 'raw': api.raw};

  /// The residency date and trips this answer was for.
  ({String visaIso, List<Trip> trips}) get inputs {
    final j = jsonDecode(body) as Map;
    final trips = <Trip>[
      for (final (i, t) in ((j['trips'] as List?) ?? const []).indexed)
        Trip(id: 's$i', departure: (t as Map)['departure'] as String, returned: t['return'] as String),
    ];
    return (visaIso: j['residency'] as String, trips: trips);
  }
}

class SavedResultsNotifier extends Notifier<Map<String, SavedResult>> {
  @override
  Map<String, SavedResult> build() {
    final raw = ref.read(sharedPrefsProvider).getString(savedResultsKey);
    if (raw == null) return {};
    try {
      final j = jsonDecode(raw) as Map;
      final out = <String, SavedResult>{};
      for (final e in j.entries) {
        try {
          final v = e.value as Map;
          out['${e.key}'] = SavedResult(body: v['body'] as String, api: ApiCalc.parse(v['raw']));
        } on Object {
          // one unreadable entry never hides the others
        }
      }
      return out;
    } on Object {
      return {};
    }
  }

  void save(String entryId, String body, ApiCalc api) {
    final old = state[entryId];
    if (old != null && old.body == body && jsonEncode(old.api.raw) == jsonEncode(api.raw)) return;
    final next = {...state, entryId: SavedResult(body: body, api: api)};
    state = next;
    ref.read(sharedPrefsProvider).setString(savedResultsKey, jsonEncode({for (final e in next.entries) e.key: e.value.toJson()}));
  }
}

final savedResultsProvider = NotifierProvider<SavedResultsNotifier, Map<String, SavedResult>>(SavedResultsNotifier.new);
