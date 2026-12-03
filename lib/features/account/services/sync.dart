import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers.dart';

/// Only bookkeeping for uploads. The person's data stays in its existing keys, which this code only reads.
const syncStoreKey = 'cnz.sync.v1';

/// The existing local records that belong to an account. `cnz.entries.v1` holds each residency (resident visa grant)
/// date with its trips; `cnz.calculator.v1` is the original single-entry form of the same data. Eligibility results are
/// not included: they are always recalculated from these. The profile picture and newsletter state stay on the device.
const syncedKeys = ['cnz.entries.v1', 'cnz.calculator.v1', 'cnz.profile.v1', 'cnz.checklist.v1'];

/// A read-only copy of the local data, taken for upload.
class LocalSnapshot {
  const LocalSnapshot(this.records);
  final Map<String, Object?> records;

  factory LocalSnapshot.read(SharedPreferences prefs) {
    final records = <String, Object?>{};
    for (final key in syncedKeys) {
      final raw = prefs.getString(key);
      if (raw == null) continue;
      try {
        records[key] = jsonDecode(raw);
      } on FormatException {
        // an unreadable record is left where it is and not uploaded
      }
    }
    return LocalSnapshot(records);
  }

  bool get isEmpty => records.isEmpty;

  /// Identical data gives an identical string, so an unchanged snapshot is never uploaded twice.
  String get fingerprint => jsonEncode({for (final k in records.keys.toList()..sort()) k: records[k]});
}

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;
}

/// What the app needs from the server for data. [upload] must be idempotent for the same [idempotencyKey].
abstract interface class SyncRepository {
  bool get isAvailable;
  Future<bool> hasRemoteData(String userId);
  Future<void> upload(String userId, LocalSnapshot snapshot, {required String idempotencyKey});
}

class UnavailableSyncRepository implements SyncRepository {
  const UnavailableSyncRepository();
  @override
  bool get isAvailable => false;
  @override
  Future<bool> hasRemoteData(String userId) async => throw const SyncException('Sync is not available yet.');
  @override
  Future<void> upload(String userId, LocalSnapshot snapshot, {required String idempotencyKey}) async =>
      throw const SyncException('Sync is not available yet.');
}

final syncRepositoryProvider = Provider<SyncRepository>((ref) => const UnavailableSyncRepository());

enum LinkResult { unavailable, nothingToUpload, alreadyUploaded, uploaded, conflict, failed }

/// Links a guest's existing data to an account. Rules:
///  * local data is never changed or removed, whatever happens;
///  * if the account already holds data and this device has not uploaded to it, nothing is sent (a conflict for a
///    future, explicit resolution step);
///  * a failed upload can be retried and reuses its idempotency key, so the server applies it once;
///  * an unchanged snapshot is not uploaded again.
///
/// Not yet called by any screen: there is no server to call.
class GuestDataLinker {
  GuestDataLinker(this._prefs, this._repo);
  final SharedPreferences _prefs;
  final SyncRepository _repo;

  Map<String, dynamic> _bookkeeping(String userId) {
    try {
      final j = jsonDecode(_prefs.getString(syncStoreKey) ?? '{}') as Map<String, dynamic>;
      return j['userId'] == userId ? j : {'userId': userId};
    } catch (_) {
      return {'userId': userId};
    }
  }

  Future<LinkResult> link(String userId) async {
    if (!_repo.isAvailable) return LinkResult.unavailable;
    final snapshot = LocalSnapshot.read(_prefs);
    if (snapshot.isEmpty) return LinkResult.nothingToUpload;
    final book = _bookkeeping(userId);
    final print = snapshot.fingerprint;
    if (book['uploaded'] == print) return LinkResult.alreadyUploaded;
    try {
      // "pendingFor" means an earlier attempt of ours may have reached the server: that is a retry, not a conflict.
      final ours = book['uploaded'] != null || book['pendingFor'] != null;
      if (!ours && await _repo.hasRemoteData(userId)) return LinkResult.conflict;
      final key = book['pendingFor'] == print ? book['key'] as String : _newKey();
      await _prefs.setString(syncStoreKey, jsonEncode({...book, 'pendingFor': print, 'key': key}));
      await _repo.upload(userId, snapshot, idempotencyKey: key);
      await _prefs.setString(syncStoreKey, jsonEncode({'userId': userId, 'uploaded': print}));
      return LinkResult.uploaded;
    } on SyncException {
      return LinkResult.failed;
    }
  }

  static String _newKey() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}

final guestDataLinkerProvider =
    Provider<GuestDataLinker>((ref) => GuestDataLinker(ref.read(sharedPrefsProvider), ref.read(syncRepositoryProvider)));
