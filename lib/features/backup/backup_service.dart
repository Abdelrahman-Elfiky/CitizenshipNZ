import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers.dart';
import '../calculator/services/calculator_state.dart';
import '../checklist/services/checklist_state.dart';
import '../newsletter/services/newsletter_state.dart';
import '../profile/services/avatar_state.dart';
import '../profile/services/profile_state.dart';
import 'backup_codec.dart';

export 'backup_codec.dart';

/// The previous values of everything a restore touches, kept only while it runs.
const restoreJournalKey = 'cnz.restore.journal.v1';

const _restoreKeys = [...backupDataKeys, avatarStoreKey];

/// Backup and restore are offered on iPhone only (the file screens are native iOS code).
bool get backupSupported => defaultTargetPlatform == TargetPlatform.iOS;

/// The Files app screens and the photo file, implemented natively (BackupFiles.swift).
class BackupFiles {
  const BackupFiles();
  static const _channel = MethodChannel('nz.citizenship/backup');

  /// True when the person saved the file, false when they cancelled.
  Future<bool> save(String name, String contents) async =>
      await _channel.invokeMethod<bool>('save', {'name': name, 'contents': contents}) ?? false;

  /// The chosen file's text, or null when cancelled.
  Future<String?> open() => _channel.invokeMethod<String>('open');

  /// Writes the picture into the app's private photo folder and returns its path.
  Future<String?> storePhoto(List<int> bytes) => _channel.invokeMethod<String>('storePhoto', Uint8List.fromList(bytes));

  /// Where a stored picture is now (iOS moves the app's folder between updates), or null if it is gone.
  Future<String?> resolvePhoto(String name) =>
      const MethodChannel('nz.citizenship/avatar').invokeMethod<String>('resolve', name);

  /// Encrypts [plaintext] with a key made from [passphrase]. The passphrase is used and forgotten.
  Future<EncryptedBackup> encrypt(String plaintext, String passphrase, String createdAt) async {
    final r = await _channel.invokeMapMethod<String, Object?>('encrypt', {
      'plaintext': plaintext,
      'passphrase': passphrase,
      'iterations': kdfIterations,
      'context': encryptionContext(createdAt, kdfIterations),
    });
    return EncryptedBackup(
        createdAt: createdAt,
        iterations: kdfIterations,
        salt: r!['salt']! as Uint8List,
        nonce: r['nonce']! as Uint8List,
        data: r['data']! as Uint8List);
  }

  /// The decrypted text, or null when the passphrase is wrong or the contents were altered.
  Future<String?> decrypt(EncryptedBackup b, String passphrase) async {
    try {
      return await _channel.invokeMethod<String>('decrypt', {
        'passphrase': passphrase,
        'iterations': b.iterations,
        'context': b.context,
        'salt': b.salt,
        'nonce': b.nonce,
        'data': b.data,
      });
    } on PlatformException catch (e) {
      if (e.code == 'auth') return null;
      rethrow;
    }
  }

  /// Removes stored pictures other than [keep].
  Future<void> prunePhotos(String? keep) =>
      const MethodChannel('nz.citizenship/avatar').invokeMethod<void>('prune', keep);
}

final backupFilesProvider = Provider<BackupFiles>((ref) => const BackupFiles());

Future<void> _write(SharedPreferences prefs, String key, String? value) async {
  final ok = value == null ? await prefs.remove(key) : await prefs.setString(key, value);
  if (!ok) throw const BackupException('The data could not be saved.');
}

/// Puts back the values from before a restore that did not finish (the app was closed part way through, or a write
/// failed). Called at start-up before anything reads storage.
Future<void> recoverInterruptedRestore(SharedPreferences prefs) async {
  final raw = prefs.getString(restoreJournalKey);
  if (raw == null) return;
  Map<String, dynamic>? before;
  try {
    before = jsonDecode(raw) as Map<String, dynamic>;
  } catch (_) {
    // The journal is written before any record changes, so an unreadable one means nothing was changed.
  }
  if (before != null) {
    for (final key in _restoreKeys) {
      await _write(prefs, key, before[key] as String?);
    }
  }
  await prefs.remove(restoreJournalKey);
}

class BackupService {
  BackupService(this._ref);
  final Ref _ref;

  SharedPreferences get _prefs => _ref.read(sharedPrefsProvider);
  BackupFiles get _files => _ref.read(backupFilesProvider);

  Map<String, String> _records() => {
        for (final key in backupDataKeys)
          if (_prefs.getString(key) != null) key: _prefs.getString(key)!,
      };

  // The stored record, not the avatar shown on screen: that is briefly empty while a moved photo is being found.
  String? get _photoPath => _prefs.getString(avatarStoreKey);

  /// What this phone holds now.
  BackupSummary current() => summarise(_records(), hasPhoto: _photoPath != null);

  bool get hasData => _records().isNotEmpty;

  /// The saved photo's bytes, or null when none is saved. A saved photo that cannot be read stops the backup.
  Future<List<int>?> _readPhoto() async {
    final stored = _photoPath;
    if (stored == null) return null;
    const unreadable = BackupException(
        'Your profile photo could not be read, so no backup was made. Choose the photo again on Profile, then retry.');
    try {
      var path = stored;
      if (!File(path).existsSync()) {
        final moved = await _files.resolvePhoto(stored.split('/').last);
        if (moved == null) throw unreadable;
        path = moved;
      }
      final bytes = await File(path).readAsBytes();
      if (bytes.length < 2 || bytes[0] != 0xFF || bytes[1] != 0xD8) throw unreadable;
      return bytes;
    } on FileSystemException {
      throw unreadable;
    } on PlatformException {
      throw unreadable;
    } on MissingPluginException {
      throw unreadable;
    }
  }

  /// The unencrypted document of a new backup, checked by reading it back. It must only be written out by [seal].
  Future<String> prepare({DateTime? now}) async {
    final data = _records();
    if (data.isEmpty) throw const BackupException('There is nothing to back up yet.');
    final photo = await _readPhoto();
    final text = encodeBackup(Backup(createdAt: now ?? DateTime.now(), data: data, photo: photo));
    try {
      decodeBackup(text);
    } on BackupException {
      throw const BackupException('Some saved data could not be backed up, so no file was made.');
    }
    return text;
  }

  /// The encrypted file for a [prepare]d document.
  Future<String> seal(String plain, String passphrase) async {
    if (passphrase.length < minPassphraseLength) {
      throw const BackupException('Use a passphrase of at least $minPassphraseLength characters.');
    }
    final sealed = await _files.encrypt(plain, passphrase, decodeBackup(plain).createdAt.toUtc().toIso8601String());
    final text = encodeEncrypted(sealed);
    if (text.length > maxBackupChars) throw const BackupException('The backup is too large to save.');
    return text;
  }

  /// Decrypts and fully validates. Null when the passphrase does not open the file; nothing is changed either way.
  Future<Backup?> unlock(EncryptedBackup file, String passphrase) async {
    final plain = await _files.decrypt(file, passphrase);
    return plain == null ? null : decodeBackup(plain);
  }

  /// Replaces everything on this phone with [backup]. Either all of it is applied or nothing changes.
  Future<void> restore(Backup backup) async {
    String? photoPath;
    if (backup.photo != null) {
      photoPath = await _files.storePhoto(backup.photo!);
      if (photoPath == null) throw const BackupException('The profile photo could not be saved, so nothing was changed.');
    }
    final before = {for (final key in _restoreKeys) key: _prefs.getString(key)};
    try {
      await _write(_prefs, restoreJournalKey, jsonEncode(before));
      for (final key in backupDataKeys) {
        await _write(_prefs, key, backup.data[key]);
      }
      await _write(_prefs, avatarStoreKey, photoPath);
      await _write(_prefs, restoreJournalKey, null);
    } catch (_) {
      await recoverInterruptedRestore(_prefs);
      _reload();
      throw const BackupException('The backup could not be restored. Your previous data is unchanged.');
    }
    _reload();
    try {
      await _files.prunePhotos(photoPath?.split('/').last);
    } on PlatformException {
      // an unused picture is left behind
    } on MissingPluginException {
      // no native side (tests)
    }
  }

  /// Makes every screen (and through them the widget) read the stored records again.
  void _reload() {
    _ref.invalidate(calculatorProvider);
    _ref.invalidate(checklistProvider);
    _ref.invalidate(newsletterProvider);
    _ref.invalidate(avatarProvider);
    _ref.invalidate(profileProvider);
  }
}

final backupServiceProvider = Provider<BackupService>(BackupService.new);
