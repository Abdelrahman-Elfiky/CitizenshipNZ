# Backup and restore (iPhone)

Settings > "Backup and restore". iPhone only; Android does not show it.

## What a backup holds
Profile, residency entries and trips (including the older single-entry record), checklist ticks and notes, newsletter
choices and the profile photo. Not included: the widget's copy of the result (the app rebuilds it), widget placement,
practice quiz progress (never saved) and records left by older builds that had accounts.

A saved photo that cannot be found or read stops the export with a message; choose the photo again on Profile.

## Saving and restoring
- Save: choose a passphrase (8 characters or more, typed twice), then a place in Files. Keep a copy outside the phone.
- Restore: choose the file, enter its passphrase, check the summary, then Replace. Restoring replaces everything; it
  does not merge. A wrong passphrase, damaged file or cancel changes nothing.
- On another iPhone: copy the file there (iCloud Drive, AirDrop), finish setup, then restore with the same passphrase.
  The passphrase is not stored anywhere and is not tied to the device or signing team. If it is forgotten, the file
  cannot be recovered.

## File format
JSON, `kind: citizenshipnz-backup`.
- **Version 2** (all new files): `createdAt`, `kdf: PBKDF2-SHA256`, `iterations: 600000`, `cipher: AES-256-GCM`,
  `salt` (16 bytes), `nonce` (12 bytes), `data` (ciphertext + 16-byte tag), binary fields in base64. Salt and nonce are
  new for every file. The header text is authenticated with the data. The passphrase is NFC-normalised UTF-8. The file
  reveals only when it was made and roughly its size.
- **Version 1** (earlier, unencrypted): still restorable, no passphrase. It is also the document inside version 2.

Code: `lib/features/backup/`, `ios/Runner/BackupFiles.swift`, `ios/Runner/BackupCrypto.swift`.
Tests: `test/backup_test.dart` (with a stand-in cipher) and `ios/RunnerTests` (the real cipher).

Limits: protection depends on the passphrase's strength; anyone with the file can try guesses offline.

## App Store export compliance
The app encrypts user files, so it does use encryption. It uses only the algorithms built into iOS (CommonCrypto,
CryptoKit) and bundles no cryptography library. On our understanding of Apple's rules this is exempt from uploading
export documentation, and `ITSAppUsesNonExemptEncryption = false` in `ios/Runner/Info.plist` stays as it is.

This has NOT been checked against Apple's current pages and is not legal advice. Before uploading, the account holder
should read App Store Connect's export compliance questions and answer that the app uses only the encryption in Apple's
operating system. Distributors may also have their own export duties (for example US rules for mass-market encryption,
or France); confirm if unsure.
