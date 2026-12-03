import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/buttons.dart';
import 'package:citizenshipnz/core/widgets/cards.dart';
import 'package:citizenshipnz/features/account/models/account.dart';
import 'package:citizenshipnz/features/account/screens/account_screens.dart';
import 'package:citizenshipnz/features/account/services/auth_controller.dart';
import 'package:citizenshipnz/features/account/services/auth_repository.dart';
import 'package:citizenshipnz/features/account/services/sync.dart';
import 'package:citizenshipnz/features/account/widgets/account_section.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const guestData = {
  'cnz.calculator.v1': '{"visaIso":"2021-06-15","trips":[{"id":"a","departure":"2023-03-01","return":"2023-03-20"}]}',
  'cnz.profile.v1': '{"onboarded":true,"firstName":"Sam","email":"","noTravel":false}',
};

/// Test double only: the app itself never contains a pretend account.
class TestAuth implements AuthRepository {
  bool offline = false;
  @override
  bool get isAvailable => true;
  AccountUser _user(String email) {
    if (offline) throw const AuthException(AuthFailure.network);
    return AccountUser(id: 'u1', email: email);
  }

  @override
  Future<AccountUser?> restore() async => null;
  @override
  Future<AccountUser> register({required String email, required String password, String firstName = ''}) async => _user(email);
  @override
  Future<AccountUser> signIn({required String email, required String password}) async => _user(email);
  @override
  Future<void> signOut() async {}
  @override
  Future<void> requestPasswordReset(String email) async {}
}

class TestSync implements SyncRepository {
  bool remote = false, fail = false;
  final keys = <String>[];
  @override
  bool get isAvailable => true;
  @override
  Future<bool> hasRemoteData(String userId) async => remote;
  @override
  Future<void> upload(String userId, LocalSnapshot snapshot, {required String idempotencyKey}) async {
    keys.add(idempotencyKey);
    if (fail) throw const SyncException('down');
  }
}

Future<SharedPreferences> prefsWith(Map<String, Object> v) async {
  SharedPreferences.setMockInitialValues(v);
  return SharedPreferences.getInstance();
}

Map<String, Object?> dump(SharedPreferences p) => {for (final k in p.getKeys()) k: p.get(k)};

void main() {
  Future<ProviderContainer> make({AuthRepository? auth}) async {
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(await prefsWith(guestData)),
      if (auth != null) authRepositoryProvider.overrideWithValue(auth),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  group('guest mode without a server', () {
    test('is the default; guest data is readable; every account action says it is unavailable and stores nothing', () async {
      final c = await make();
      final prefs = c.read(sharedPrefsProvider);
      final before = dump(prefs);
      expect(c.read(authProvider).isGuest, isTrue);
      expect(c.read(calculatorProvider).visaIso, '2021-06-15');
      expect(c.read(calculatorProvider).trips, hasLength(1));
      final auth = c.read(authProvider.notifier);
      final unavailable = throwsA(isA<AuthException>().having((e) => e.failure, 'failure', AuthFailure.unavailable));
      await expectLater(auth.register(email: 'a@b.co', password: 'long enough'), unavailable);
      await expectLater(auth.signIn(email: 'a@b.co', password: 'x'), unavailable);
      await expectLater(auth.requestPasswordReset('a@b.co'), unavailable);
      expect(c.read(authProvider).isGuest, isTrue);
      expect(c.read(authProvider).busy, isFalse);
      expect(dump(prefs), before, reason: 'no password, account or flag was written');
      expect(await c.read(guestDataLinkerProvider).link('u1'), LinkResult.unavailable);
      expect(dump(prefs), before);
    });

    test('invalid input is rejected before any request', () async {
      final c = await make();
      final invalid = throwsA(isA<AuthException>().having((e) => e.failure, 'failure', AuthFailure.invalidInput));
      await expectLater(c.read(authProvider.notifier).register(email: 'nope', password: 'long enough'), invalid);
      await expectLater(c.read(authProvider.notifier).register(email: 'a@b.co', password: 'short'), invalid);
    });
  });

  group('authentication states with a test server', () {
    test('sign in, then sign out, leaves local data untouched', () async {
      final c = await make(auth: TestAuth());
      final before = dump(c.read(sharedPrefsProvider));
      await c.read(authProvider.notifier).signIn(email: 'a@b.co', password: 'secret123');
      expect(c.read(authProvider).user!.email, 'a@b.co');
      await c.read(authProvider.notifier).signOut();
      expect(c.read(authProvider).isGuest, isTrue);
      expect(dump(c.read(sharedPrefsProvider)), before);
    });

    test('offline keeps the guest state', () async {
      final c = await make(auth: TestAuth()..offline = true);
      await expectLater(c.read(authProvider.notifier).signIn(email: 'a@b.co', password: 'x'), throwsA(isA<AuthException>()));
      expect(c.read(authProvider).isGuest, isTrue);
      expect(c.read(authProvider).busy, isFalse);
    });
  });

  group('linking guest data', () {
    test('a failed upload keeps local data and retries with the same key; success is not repeated', () async {
      final prefs = await prefsWith(guestData);
      final repo = TestSync()..fail = true;
      final linker = GuestDataLinker(prefs, repo);
      expect(await linker.link('u1'), LinkResult.failed);
      for (final e in guestData.entries) {
        expect(prefs.getString(e.key), e.value);
      }
      repo.fail = false;
      repo.remote = true; // the first attempt may have reached the server: still our retry, not a conflict
      expect(await linker.link('u1'), LinkResult.uploaded);
      expect(repo.keys[0], repo.keys[1]);
      expect(await linker.link('u1'), LinkResult.alreadyUploaded);
      expect(repo.keys, hasLength(2));
    });

    test('existing cloud data is never overwritten', () async {
      final repo = TestSync()..remote = true;
      expect(await GuestDataLinker(await prefsWith(guestData), repo).link('u1'), LinkResult.conflict);
      expect(repo.keys, isEmpty);
    });
  });

  group('screens', () {
    Future<void> pump(WidgetTester t, Widget child) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(UncontrolledProviderScope(container: await make(), child: MaterialApp(home: child)));
    }

    testWidgets('profile shows guest mode with both buttons and no sign out', (t) async {
      await pump(t, const Scaffold(body: AccountSection()));
      expect(find.text('Guest mode'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign out'), findsNothing);
    });

    testWidgets('create account warns up front, hides the password and never claims success', (t) async {
      await pump(t, const AccountFormScreen(form: AccountForm.register));
      expect(find.text('Not available yet'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(1), 'a@b.co');
      await t.enterText(find.byType(TextField).at(2), 'long enough');
      await t.enterText(find.byType(TextField).at(3), 'long enough');
      expect(t.widget<TextField>(find.byType(TextField).at(2)).obscureText, isTrue);
      await t.ensureVisible(find.widgetWithText(AppButton, 'Create account'));
      await t.tap(find.widgetWithText(AppButton, 'Create account'));
      await t.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is Callout && w.kind == CalloutKind.cream), findsOneWidget);
      expect(find.textContaining("You're signed in"), findsNothing);
    });
  });
}
