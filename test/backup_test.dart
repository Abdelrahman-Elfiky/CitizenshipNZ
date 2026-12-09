import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/features/backup/backup_section.dart';
import 'package:citizenshipnz/features/backup/backup_service.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:citizenshipnz/features/checklist/services/checklist_state.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/newsletter/services/newsletter_state.dart';
import 'package:citizenshipnz/features/profile/services/avatar_state.dart';
import 'package:citizenshipnz/features/profile/services/profile_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _stored = <String, Object>{
  'cnz.profile.v1': '{"onboarded":true,"firstName":"Sam Tāne","email":"sam@example.com","noTravel":false}',
  'cnz.entries.v1': '{"v":1,"selectedId":"e2","entries":['
      '{"id":"e1","visaIso":"2020-02-29","trips":[{"id":"t1","departure":"2021-01-05","return":"2021-02-01"}]},'
      '{"id":"e2","visaIso":"2022-01-01","trips":[{"id":"t2","departure":"2023-03-01","return":"2023-03-10"},{"id":"t3","departure":"2027-06-01","return":"2027-06-02"}]}]}',
  'cnz.calculator.v1': '{"visaIso":"2022-01-01","trips":[{"id":"t2","departure":"2023-03-01","return":"2023-03-10"},{"id":"t3","departure":"2027-06-01","return":"2027-06-02"}]}',
  'cnz.checklist.v1': '{"method":"paper","checked":{"a":true,"b":true},"notes":{"a":"in the drawer"}}',
  'cnz.newsletter.v1': '{"subscribed":false,"declines":2,"lastDeclinedMs":1760000000000}',
};

const _other = <String, Object>{
  'cnz.profile.v1': '{"onboarded":true,"firstName":"Other","email":"","noTravel":true}',
  'cnz.calculator.v1': '{"visaIso":"2019-05-05","trips":[]}',
};

class _FakeFiles extends BackupFiles {
  _FakeFiles({this.toOpen, this.failPhoto = false, this.dir, this.movedTo});
  /// Where the native side finds a moved photo.
  final String? movedTo;
  String? toOpen;
  String? saved;
  String? savedName;
  final bool failPhoto;
  final Directory? dir;

  @override
  Future<bool> save(String name, String contents) async {
    savedName = name;
    saved = contents;
    return true;
  }

  @override
  Future<String?> open() async => toOpen;

  @override
  Future<String?> storePhoto(List<int> bytes) async {
    if (failPhoto) return null;
    final f = File('${dir!.path}/avatar_restored.jpg')..writeAsBytesSync(bytes);
    return f.path;
  }

  @override
  Future<void> prunePhotos(String? keep) async {}

  @override
  Future<String?> resolvePhoto(String name) async => movedTo != null && movedTo!.endsWith('/$name') ? movedTo : null;

  // A stand-in for the iOS cipher (tested in ios/RunnerTests): reversible, and refuses another passphrase or header.
  @override
  Future<EncryptedBackup> encrypt(String plaintext, String passphrase, String createdAt) async => EncryptedBackup(
      createdAt: createdAt,
      iterations: kdfIterations,
      salt: Uint8List(16),
      nonce: Uint8List(12),
      data: Uint8List.fromList(utf8.encode(jsonEncode([passphrase, encryptionContext(createdAt, kdfIterations), plaintext]))));

  @override
  Future<String?> decrypt(EncryptedBackup b, String passphrase) async {
    final parts = jsonDecode(utf8.decode(b.data)) as List;
    return parts[0] == passphrase && parts[1] == b.context ? parts[2] as String : null;
  }
}

/// Preferences whose write of one key fails, to check that a restore never leaves a mixture behind.
class _FailingPrefs implements SharedPreferences {
  _FailingPrefs(this.real, this.failKey);
  final SharedPreferences real;
  final String failKey;
  bool failed = false;

  @override
  String? getString(String key) => real.getString(key);

  @override
  Future<bool> setString(String key, String value) async {
    if (key == failKey && !failed) {
      failed = true;
      return false;
    }
    return real.setString(key, value);
  }

  @override
  Future<bool> remove(String key) => real.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<SharedPreferences> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(Map.of(values));
  final p = await SharedPreferences.getInstance();
  await p.reload();
  return p;
}

ProviderContainer _container(SharedPreferences prefs, [BackupFiles? files]) {
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    if (files != null) backupFilesProvider.overrideWithValue(files),
  ]);
  addTearDown(c.dispose);
  return c;
}

Map<String, String?> _snapshot(SharedPreferences p) => {for (final k in [...backupDataKeys, avatarStoreKey, restoreJournalKey]) k: p.getString(k)};

/// The version 1 document, which is also what a version 2 file encrypts.
Future<String> _backupOf(Map<String, Object> values) async =>
    _container(await _prefs(values), _FakeFiles()).read(backupServiceProvider).prepare(now: DateTime.utc(2026, 12, 8, 3));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cnz_backup'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('export', () {
    test('holds every stored record exactly, with the format version', () async {
      final text = await _backupOf(_stored);
      final j = jsonDecode(text) as Map<String, dynamic>;
      expect(j['kind'], backupKind);
      expect(j['formatVersion'], 1);
      expect(j['data'], _stored);
      final b = decodeBackup(text);
      expect(b.summary.description, 'profile "Sam Tāne", 2 residency dates, 3 trips, 2 checklist ticks, no profile photo');
    });

    test('includes the profile photo', () async {
      final photo = File('${dir.path}/avatar_1.jpg')..writeAsBytesSync([0xFF, 0xD8, 1, 2, 3]);
      final text = await _backupOf({..._stored, avatarStoreKey: photo.path});
      expect(decodeBackup(text).photo, [0xFF, 0xD8, 1, 2, 3]);
    });

    test('with nothing saved, makes no file', () async {
      final service = _container(await _prefs({})).read(backupServiceProvider);
      expect(service.prepare(), throwsA(isA<BackupException>()));
    });
  });

  group('round trip', () {
    test('restoring onto an empty phone gives identical records and the same result', () async {
      final source = _container(await _prefs(_stored));
      final expected = source.read(eligibilityProvider)!.earliestIso;
      final text = await source.read(backupServiceProvider).prepare();

      final prefs = await _prefs({});
      final c = _container(prefs, _FakeFiles());
      expect(c.read(profileProvider).onboarded, isFalse);
      await c.read(backupServiceProvider).restore(decodeBackup(text));

      expect({for (final k in backupDataKeys) k: prefs.getString(k)}, _stored);
      expect(prefs.containsKey(restoreJournalKey), isFalse);
      expect(c.read(profileProvider).firstName, 'Sam Tāne');
      expect(c.read(profileProvider).email, 'sam@example.com');
      final calc = c.read(calculatorProvider);
      expect(calc.entries.map((e) => e.visaIso), ['2020-02-29', '2022-01-01']);
      expect(calc.selectedId, 'e2');
      expect(calc.trips.map((t) => '${t.departure}/${t.returned}'), ['2023-03-01/2023-03-10', '2027-06-01/2027-06-02']);
      expect(c.read(checklistProvider).notes, {'a': 'in the drawer'});
      expect(c.read(newsletterProvider).declines, 2);
      expect(c.read(eligibilityProvider)!.earliestIso, expected);
    });

    test('restores the photo, and replaces rather than mixes old records', () async {
      final photo = File('${dir.path}/avatar_1.jpg')..writeAsBytesSync([0xFF, 0xD8, 9]);
      final text = await _backupOf({..._stored, avatarStoreKey: photo.path});

      final prefs = await _prefs(_other);
      final c = _container(prefs, _FakeFiles(dir: dir));
      await c.read(backupServiceProvider).restore(decodeBackup(text));
      expect(File(c.read(avatarProvider)!).readAsBytesSync(), [0xFF, 0xD8, 9]);
      expect({for (final k in backupDataKeys) k: prefs.getString(k)}, _stored);
    });

    test('data from before multiple residency dates is kept', () async {
      final text = await _backupOf(_other);
      final prefs = await _prefs({});
      final c = _container(prefs, _FakeFiles());
      await c.read(backupServiceProvider).restore(decodeBackup(text));
      expect(c.read(calculatorProvider).visaIso, '2019-05-05');
    });
  });

  group('invalid files change nothing', () {
    late String good;
    setUp(() async => good = await _backupOf(_stored));

    String edit(void Function(Map<String, dynamic>) change) {
      final j = jsonDecode(good) as Map<String, dynamic>;
      change(j);
      return jsonEncode(j);
    }

    test('are rejected with a clear message', () {
      final cases = <String, String>{
        'empty': '',
        'not JSON': 'hello',
        'other JSON': '{"a":1}',
        'cut off': good.substring(0, good.length ~/ 2),
        'newer format': edit((j) => j['formatVersion'] = 2),
        'edited record': edit((j) => (j['data'] as Map)['cnz.profile.v1'] = '{"firstName":"X"}'),
        'missing record': edit((j) => (j['data'] as Map).remove('cnz.entries.v1')),
        'unknown key': edit((j) => (j['data'] as Map)['flutter.other'] = '1'),
        'no data': edit((j) => j.remove('data')),
        'too large': 'x' * (maxBackupChars + 1),
      };
      for (final c in cases.entries) {
        expect(() => decodeBackup(c.value), throwsA(isA<BackupException>()), reason: c.key);
      }
    });

    test('a bad trip is refused even with a correct checksum, instead of being dropped on load', () {
      final bad = encodeBackup(Backup(createdAt: DateTime.utc(2026), data: {
        entriesKey: '{"entries":[{"id":"e","visaIso":"2022-01-01","trips":[{"id":"t","departure":"2023-02-30","return":"2023-03-01"}]}]}',
      }));
      expect(() => decodeBackup(bad), throwsA(isA<BackupException>()));
    });

    test('a failed write puts the previous data back', () async {
      final real = await _prefs(_other);
      final before = _snapshot(real);
      final c = _container(_FailingPrefs(real, checklistKey), _FakeFiles());
      await expectLater(c.read(backupServiceProvider).restore(decodeBackup(good)), throwsA(isA<BackupException>()));
      expect(_snapshot(real), before);
    });

    test('a photo that cannot be saved stops the restore first', () async {
      final photo = File('${dir.path}/avatar_1.jpg')..writeAsBytesSync([0xFF, 0xD8]);
      final text = await _backupOf({..._stored, avatarStoreKey: photo.path});
      final prefs = await _prefs(_other);
      final before = _snapshot(prefs);
      final c = _container(prefs, _FakeFiles(failPhoto: true));
      await expectLater(c.read(backupServiceProvider).restore(decodeBackup(text)), throwsA(isA<BackupException>()));
      expect(_snapshot(prefs), before);
    });

    test('a restore cut off by the app closing is undone at the next start', () async {
      final prefs = await _prefs({
        'cnz.profile.v1': _stored['cnz.profile.v1']!,
        'cnz.checklist.v1': _stored['cnz.checklist.v1']!,
        restoreJournalKey: jsonEncode({..._other}),
      });
      await recoverInterruptedRestore(prefs);
      expect(prefs.getString(profileKey), _other[profileKey]);
      expect(prefs.getString(calculatorKey), _other[calculatorKey]);
      expect(prefs.containsKey(checklistKey), isFalse);
      expect(prefs.containsKey(restoreJournalKey), isFalse);
    });
  });

  group('profile photo', () {
    const bytes = [0xFF, 0xD8, 4, 5, 6];
    const stale = '/old/container/Library/Application Support/avatar/avatar_1.jpg';

    test('is found after iOS moved the app folder, and restores', () async {
      final moved = File('${dir.path}/avatar_1.jpg')..writeAsBytesSync(bytes);
      final prefs = await _prefs({..._stored, avatarStoreKey: stale});
      final service = _container(prefs, _FakeFiles(movedTo: moved.path)).read(backupServiceProvider);
      expect(service.current().hasPhoto, isTrue);
      final text = await service.seal(await service.prepare(), 'correct horse');
      expect(prefs.getString(avatarStoreKey), stale, reason: 'exporting changes nothing');

      final c = _container(await _prefs({}), _FakeFiles(dir: dir));
      final target = c.read(backupServiceProvider);
      await target.restore((await target.unlock(readBackupFile(text) as EncryptedBackup, 'correct horse'))!);
      expect(File(c.read(avatarProvider)!).readAsBytesSync(), bytes);
    });

    test('that is gone, unreadable or not a picture stops the backup', () async {
      final notAPicture = File('${dir.path}/avatar_2.jpg')..writeAsStringSync('xx');
      final folder = Directory('${dir.path}/avatar_3.jpg')..createSync();
      for (final path in [stale, notAPicture.path, folder.path]) {
        final service = _container(await _prefs({..._stored, avatarStoreKey: path}), _FakeFiles()).read(backupServiceProvider);
        await expectLater(service.prepare(),
            throwsA(isA<BackupException>().having((e) => e.message, 'message', contains('profile photo could not be read'))),
            reason: path);
      }
    });
  });

  group('encrypted (version 2)', () {
    late BackupService service;
    late String file;
    setUp(() async {
      service = _container(await _prefs(_stored), _FakeFiles()).read(backupServiceProvider);
      file = await service.seal(await service.prepare(), 'correct horse');
    });

    String edit(void Function(Map<String, dynamic>) change) {
      final j = jsonDecode(file) as Map<String, dynamic>;
      change(j);
      return jsonEncode(j);
    }

    test('shows no personal data and records how it was encrypted', () {
      final j = jsonDecode(file) as Map<String, dynamic>;
      expect(j.keys, ['kind', 'formatVersion', 'createdAt', 'kdf', 'iterations', 'cipher', 'salt', 'nonce', 'data']);
      expect([j['formatVersion'], j['kdf'], j['iterations'], j['cipher']], [2, 'PBKDF2-SHA256', 600000, 'AES-256-GCM']);
      expect(file, isNot(contains('sam@example.com')));
    });

    test('opens with the passphrase only', () async {
      final sealed = readBackupFile(file) as EncryptedBackup;
      expect((await service.unlock(sealed, 'correct horse'))!.data, _stored);
      expect(await service.unlock(sealed, 'wrong horse'), isNull);
    });

    test('a short passphrase makes no file', () async {
      expect(service.seal(await service.prepare(), 'short'), throwsA(isA<BackupException>()));
    });

    test('damaged headers are refused before a passphrase is asked for', () {
      final cases = <String, String>{
        'cut off': file.substring(0, file.length ~/ 2),
        'weak iterations': edit((j) => j['iterations'] = 1000),
        'absurd iterations': edit((j) => j['iterations'] = 2000000000),
        'other kdf': edit((j) => j['kdf'] = 'MD5'),
        'other cipher': edit((j) => j['cipher'] = 'none'),
        'bad base64': edit((j) => j['data'] = '***'),
        'short salt': edit((j) => j['salt'] = 'AA=='),
        'no nonce': edit((j) => j.remove('nonce')),
        'newer format': edit((j) => j['formatVersion'] = 3),
      };
      for (final c in cases.entries) {
        expect(() => readBackupFile(c.value), throwsA(isA<BackupException>()), reason: c.key);
      }
    });

    test('an altered date does not open', () async {
      final sealed = readBackupFile(edit((j) => j['createdAt'] = '2020-01-01T00:00:00.000Z')) as EncryptedBackup;
      expect(await service.unlock(sealed, 'correct horse'), isNull);
    });

    test('version 1 files are still read', () async {
      expect((readBackupFile(await _backupOf(_stored)) as Backup).data, _stored);
    });
  });

  group('Settings section', () {
    Future<void> pump(WidgetTester t, ProviderContainer c) => t.pumpWidget(UncontrolledProviderScope(
        container: c, child: const MaterialApp(home: Scaffold(body: BackupSection()))));

    testWidgets('saves a dated file', (t) async {
      final files = _FakeFiles();
      await pump(t, _container(await _prefs(_stored), files));
      await t.tap(find.text('Save a backup file'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'correct horse');
      await t.enterText(find.byType(TextField).last, 'correct horsf');
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.text('The two passphrases do not match.'), findsOneWidget);
      expect(files.saved, isNull);
      await t.enterText(find.byType(TextField).last, 'correct horse');
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(files.savedName, matches(r'^CitizenshipNZ-backup-\d{4}-\d{2}-\d{2}\.json$'));
      expect((await files.decrypt(readBackupFile(files.saved!) as EncryptedBackup, 'correct horse')), isNotNull);
      expect(files.saved, isNot(contains('sam@example.com')));
      expect(find.text('Backup saved.'), findsOneWidget);
    });

    testWidgets('cancelling the passphrase saves nothing', (t) async {
      final files = _FakeFiles();
      await pump(t, _container(await _prefs(_stored), files));
      await t.tap(find.text('Save a backup file'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(files.saved, isNull);
      expect(find.text('Backup not saved.'), findsOneWidget);
    });

    testWidgets('a wrong passphrase asks again and changes nothing', (t) async {
      final source = _container(await _prefs(_stored), _FakeFiles()).read(backupServiceProvider);
      final text = await source.seal(await source.prepare(), 'correct horse');
      final prefs = await _prefs(_other);
      await pump(t, _container(prefs, _FakeFiles(toOpen: text)));

      await t.tap(find.text('Restore from a backup file'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'wrong horse');
      await t.tap(find.text('Unlock'));
      await t.pumpAndSettle();
      expect(find.text('That passphrase is wrong, or the file is damaged.'), findsOneWidget);
      expect(find.text('Replace the data on this iPhone?'), findsNothing);
      expect(prefs.getString(profileKey), _other[profileKey]);

      await t.enterText(find.byType(TextField), 'correct horse');
      await t.tap(find.text('Unlock'));
      await t.pumpAndSettle();
      await t.tap(find.text('REPLACE'));
      await t.pumpAndSettle();
      expect(prefs.getString(profileKey), _stored[profileKey]);
    });

    testWidgets('asks before replacing: cancel keeps the data, confirm restores', (t) async {
      final text = await _backupOf(_stored);
      final prefs = await _prefs(_other);
      await pump(t, _container(prefs, _FakeFiles(toOpen: text)));

      await t.tap(find.text('Restore from a backup file'));
      await t.pumpAndSettle();
      expect(find.text('Replace the data on this iPhone?'), findsOneWidget);
      expect(find.textContaining('This iPhone now has: profile "Other"'), findsOneWidget);
      await t.tap(find.text('CANCEL'));
      await t.pumpAndSettle();
      expect(prefs.getString(profileKey), _other[profileKey]);
      expect(find.text('Nothing was changed.'), findsOneWidget);

      await t.tap(find.text('Restore from a backup file'));
      await t.pumpAndSettle();
      await t.tap(find.text('REPLACE'));
      await t.pumpAndSettle();
      expect(prefs.getString(profileKey), _stored[profileKey]);
      expect(find.text('Backup restored.'), findsOneWidget);
    });

    testWidgets('a bad file shows why and never asks to replace', (t) async {
      final prefs = await _prefs(_other);
      await pump(t, _container(prefs, _FakeFiles(toOpen: 'nonsense')));
      await t.tap(find.text('Restore from a backup file'));
      await t.pumpAndSettle();
      expect(find.text('That file is not a CitizenshipNZ backup.'), findsOneWidget);
      expect(find.text('Replace the data on this iPhone?'), findsNothing);
      expect(prefs.getString(profileKey), _other[profileKey]);
    });
  });

  test('app and widget take the App Group from the one build setting', () {
    String read(String p) => File(p).readAsStringSync();
    final project = read('ios/Runner.xcodeproj/project.pbxproj');
    final values = RegExp(r'APP_GROUP_ID = ([^;]+);').allMatches(project).map((m) => m[1]).toList();
    expect(values, List.filled(3, 'group.nz.citizenship.citizenshipnz.company'));
    for (final f in ['ios/Runner/Runner.entitlements', 'ios/CitizenshipWidgetExtension.entitlements']) {
      expect(read(f), contains(r'<string>$(APP_GROUP_ID)</string>'), reason: f);
    }
    for (final f in ['ios/Runner/Info.plist', 'ios/CitizenshipWidget/Info.plist']) {
      expect(read(f), matches(r'<key>AppGroupIdentifier</key>\s*<string>\$\(APP_GROUP_ID\)</string>'), reason: f);
    }
    for (final f in ['ios/Runner/AppDelegate.swift', 'ios/CitizenshipWidget/CitizenshipWidget.swift']) {
      expect(read(f), contains('forInfoDictionaryKey: "AppGroupIdentifier"'), reason: f);
      expect(read(f), isNot(contains('"group.')), reason: f);
    }
  });
}
