import 'dart:convert';
import 'dart:typed_data';

import '../calculator/services/dates.dart';

/// The portable backup file: format, strict validation and a short summary. Pure Dart, no storage or platform code.

const backupKind = 'citizenshipnz-backup';

/// Version 1 is the plain document. It is what version 2 encrypts, and version 1 files can still be restored.
const backupFormatVersion = 1;

/// Version 2: the version 1 document, encrypted with a key made from the person's passphrase. All new files.
const encryptedFormatVersion = 2;
const kdfName = 'PBKDF2-SHA256';
const cipherName = 'AES-256-GCM';
const kdfIterations = 600000;

/// A file asking for more work than this is not ours; it would only stall the phone.
const maxKdfIterations = 5000000;
const minPassphraseLength = 8;

/// A backup holds a few records and one small photo; anything much larger is not ours.
const maxBackupChars = 8 * 1024 * 1024;

const profileKey = 'cnz.profile.v1';
const entriesKey = 'cnz.entries.v1';
const calculatorKey = 'cnz.calculator.v1';
const checklistKey = 'cnz.checklist.v1';
const newsletterKey = 'cnz.newsletter.v1';

/// Every stored record that goes into a backup. The photo is carried separately because the preference is only a path.
const backupDataKeys = [profileKey, entriesKey, calculatorKey, checklistKey, newsletterKey];

/// A problem with a backup file, worded for the person reading it.
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

const _notOurs = BackupException('That file is not a CitizenshipNZ backup.');
const _damaged = BackupException('That backup is incomplete or damaged, so nothing was changed.');

const _newer = BackupException('That backup was made by a newer version of the app. Update the app, then try again.');

/// An encrypted (version 2) file before it is unlocked.
class EncryptedBackup {
  const EncryptedBackup({required this.createdAt, required this.iterations, required this.salt, required this.nonce, required this.data});

  /// ISO 8601 text, exactly as written in the file.
  final String createdAt;
  final int iterations;
  final Uint8List salt;
  final Uint8List nonce;

  /// Ciphertext followed by the 16-byte GCM tag.
  final Uint8List data;

  /// The readable header fields, authenticated with the data so none can be altered unnoticed.
  String get context => encryptionContext(createdAt, iterations);
}

String encryptionContext(String createdAt, int iterations) =>
    '$backupKind|$encryptedFormatVersion|$kdfName|$iterations|$cipherName|$createdAt';

String encodeEncrypted(EncryptedBackup b) => jsonEncode({
      'kind': backupKind,
      'formatVersion': encryptedFormatVersion,
      'createdAt': b.createdAt,
      'kdf': kdfName,
      'iterations': b.iterations,
      'cipher': cipherName,
      'salt': base64Encode(b.salt),
      'nonce': base64Encode(b.nonce),
      'data': base64Encode(b.data),
    });

/// Reads a chosen file: a [Backup] (version 1) or an [EncryptedBackup] (version 2). Throws [BackupException].
Object readBackupFile(String text) {
  if (text.length > maxBackupChars) throw _notOurs;
  Object? root;
  try {
    root = jsonDecode(text);
  } catch (_) {
    root = null; // decodeBackup words the failure
  }
  if (root is! Map || root['kind'] != backupKind || root['formatVersion'] != encryptedFormatVersion) return decodeBackup(text);

  final createdAt = root['createdAt'];
  final iterations = root['iterations'];
  if (root['kdf'] != kdfName || root['cipher'] != cipherName) throw _damaged;
  if (createdAt is! String || DateTime.tryParse(createdAt) == null) throw _damaged;
  if (iterations is! int || iterations < kdfIterations || iterations > maxKdfIterations) throw _damaged;
  Uint8List bytes(String field) {
    final v = (root as Map)[field];
    if (v is! String) throw _damaged;
    try {
      return base64Decode(v);
    } catch (_) {
      throw _damaged;
    }
  }

  final salt = bytes('salt'), nonce = bytes('nonce'), data = bytes('data');
  if (salt.length != 16 || nonce.length != 12 || data.length <= 16) throw _damaged;
  return EncryptedBackup(createdAt: createdAt, iterations: iterations, salt: salt, nonce: nonce, data: data);
}

/// What a set of records contains, for the confirmation message.
class BackupSummary {
  const BackupSummary({this.name = '', this.entries = 0, this.trips = 0, this.ticked = 0, this.hasPhoto = false});
  final String name;
  final int entries;
  final int trips;
  final int ticked;
  final bool hasPhoto;

  String get description {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    return [
      if (name.isNotEmpty) 'profile "$name"',
      count(entries, 'residency date', 'residency dates'),
      count(trips, 'trip', 'trips'),
      count(ticked, 'checklist tick', 'checklist ticks'),
      hasPhoto ? 'a profile photo' : 'no profile photo',
    ].join(', ');
  }
}

class Backup {
  const Backup({required this.createdAt, required this.data, this.photo});
  final DateTime createdAt;

  /// Stored text exactly as the app saved it, by preference key.
  final Map<String, String> data;

  /// JPEG bytes of the profile picture.
  final List<int>? photo;

  BackupSummary get summary => summarise(data, hasPhoto: photo != null);
}

/// 32-bit FNV-1a. It detects accidental damage or hand editing; it is not a security signature.
String _checksum(String text) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(text)) {
    h = ((h ^ b) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

String _payload(Map<String, String> data, String? photo) => jsonEncode([
      for (final k in backupDataKeys) data[k],
      photo,
    ]);

String encodeBackup(Backup b) {
  final photo = b.photo == null ? null : base64Encode(b.photo!);
  return jsonEncode({
    'kind': backupKind,
    'formatVersion': backupFormatVersion,
    'createdAt': b.createdAt.toUtc().toIso8601String(),
    'data': b.data,
    'photo': photo,
    'checksum': _checksum(_payload(b.data, photo)),
  });
}

/// Reads and fully validates a backup. Throws [BackupException]; it never returns partly usable data.
Backup decodeBackup(String text) {
  if (text.length > maxBackupChars) throw _notOurs;
  final Object? root;
  try {
    root = jsonDecode(text);
  } catch (_) {
    // A cut-off copy of our own file still starts with our marker.
    throw text.contains(backupKind) ? _damaged : _notOurs;
  }
  if (root is! Map || root['kind'] != backupKind) throw _notOurs;
  final version = root['formatVersion'];
  if (version is! int || version < 1) throw _damaged;
  if (version > encryptedFormatVersion) throw _newer;
  // Version 2 is read by readBackupFile; the document inside it must be version 1.
  if (version != backupFormatVersion) throw _damaged;
  final rawData = root['data'];
  final photoText = root['photo'];
  final createdAt = DateTime.tryParse('${root['createdAt']}');
  if (rawData is! Map || createdAt == null || (photoText != null && photoText is! String)) throw _damaged;

  final data = <String, String>{};
  for (final e in rawData.entries) {
    final key = e.key;
    final value = e.value;
    if (key is! String || !backupDataKeys.contains(key) || value is! String) throw _damaged;
    data[key] = value;
  }
  if (data.isEmpty || root['checksum'] != _checksum(_payload(data, photoText as String?))) throw _damaged;
  validateRecords(data);

  List<int>? photo;
  if (photoText != null) {
    try {
      photo = base64Decode(photoText);
    } catch (_) {
      throw _damaged;
    }
    if (photo.length < 2 || photo[0] != 0xFF || photo[1] != 0xD8) throw _damaged;
  }
  return Backup(createdAt: createdAt, data: data, photo: photo);
}

void _require(bool ok) {
  if (!ok) throw _damaged;
}

Map<String, dynamic> _object(String text) {
  try {
    final j = jsonDecode(text);
    if (j is Map<String, dynamic>) return j;
  } catch (_) {}
  throw _damaged;
}

void _optional<T>(Map<String, dynamic> j, String field) => _require(j[field] == null || j[field] is T);

/// The residency date and trips of one entry. Every trip must be usable: the app skips bad ones when loading, which
/// would lose them without a word.
void _checkVisaAndTrips(Map<String, dynamic> j) {
  final visa = j['visaIso'];
  _require(visa == null || (visa is String && (visa.isEmpty || isValidIsoDate(visa))));
  final trips = j['trips'];
  _require(trips == null || trips is List);
  for (final t in (trips as List? ?? const [])) {
    _require(t is Map<String, dynamic> &&
        t['id'] is String &&
        t['departure'] is String &&
        isValidIsoDate(t['departure'] as String) &&
        t['return'] is String &&
        isValidIsoDate(t['return'] as String));
  }
}

/// Throws unless every record can be loaded by the app without dropping anything.
void validateRecords(Map<String, String> data) {
  final profile = data[profileKey];
  if (profile != null) {
    final j = _object(profile);
    _optional<bool>(j, 'onboarded');
    _optional<String>(j, 'firstName');
    _optional<String>(j, 'email');
    _optional<bool>(j, 'noTravel');
  }
  final entries = data[entriesKey];
  if (entries != null) {
    final j = _object(entries);
    _optional<String>(j, 'selectedId');
    final list = j['entries'];
    _require(list is List);
    for (final e in list as List) {
      _require(e is Map<String, dynamic> && e['id'] is String);
      _checkVisaAndTrips(e as Map<String, dynamic>);
    }
  }
  final calculator = data[calculatorKey];
  if (calculator != null) _checkVisaAndTrips(_object(calculator));
  final checklist = data[checklistKey];
  if (checklist != null) {
    final j = _object(checklist);
    _optional<String>(j, 'method');
    _optional<Map<String, dynamic>>(j, 'checked');
    _optional<Map<String, dynamic>>(j, 'notes');
  }
  final newsletter = data[newsletterKey];
  if (newsletter != null) {
    final j = _object(newsletter);
    _optional<bool>(j, 'subscribed');
    _optional<int>(j, 'declines');
    _optional<int>(j, 'lastDeclinedMs');
  }
}

/// Counts what is in [data]. Tolerates anything, because it also describes what is currently on the phone.
BackupSummary summarise(Map<String, String> data, {bool hasPhoto = false}) {
  Map<String, dynamic> read(String? text) {
    if (text == null) return const {};
    try {
      final j = jsonDecode(text);
      return j is Map<String, dynamic> ? j : const {};
    } catch (_) {
      return const {};
    }
  }

  int length(Object? v) => v is List ? v.length : 0;
  final entries = read(data[entriesKey])['entries'];
  final single = read(data[calculatorKey]);
  var count = 0, trips = 0;
  if (entries is List && entries.isNotEmpty) {
    for (final e in entries.whereType<Map>()) {
      count++;
      trips += length(e['trips']);
    }
  } else if (single.isNotEmpty) {
    count = 1;
    trips = length(single['trips']);
  }
  final checked = read(data[checklistKey])['checked'];
  final name = read(data[profileKey])['firstName'];
  return BackupSummary(
    name: name is String ? name : '',
    entries: count,
    trips: trips,
    ticked: checked is Map ? checked.values.where((v) => v == true).length : 0,
    hasPhoto: hasPhoto,
  );
}
