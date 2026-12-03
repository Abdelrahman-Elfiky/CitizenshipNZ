import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/account.dart';

/// The account server's base URL, set at build time: `--dart-define=CNZ_API_BASE_URL=https://...`.
/// Setting it is not enough to turn accounts on: a real [AuthRepository] must also be written and provided.
const apiBaseUrl = String.fromEnvironment('CNZ_API_BASE_URL');

/// What the app needs from the account server. The proposed REST shapes are in docs/ACCOUNT_API.md.
/// Implementations throw [AuthException]. Passwords are passed through to the server and never stored; the session
/// token must be kept in the platform's secure storage (Keystore / Keychain), never in SharedPreferences.
abstract interface class AuthRepository {
  bool get isAvailable;

  /// The account for a previously saved session, or null. Must not fail the app when offline.
  Future<AccountUser?> restore();
  Future<AccountUser> register({required String email, required String password, String firstName});
  Future<AccountUser> signIn({required String email, required String password});
  Future<void> signOut();
  Future<void> requestPasswordReset(String email);
}

/// Used until a real server exists. It never creates, pretends to create, or remembers an account.
class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository();
  static const _no = AuthException(AuthFailure.unavailable);

  @override
  bool get isAvailable => false;
  @override
  Future<AccountUser?> restore() async => null;
  @override
  Future<AccountUser> register({required String email, required String password, String firstName = ''}) async => throw _no;
  @override
  Future<AccountUser> signIn({required String email, required String password}) async => throw _no;
  @override
  Future<void> signOut() async {}
  @override
  Future<void> requestPasswordReset(String email) async => throw _no;
}

/// Replace this one provider with the real implementation when the server is ready.
final authRepositoryProvider = Provider<AuthRepository>((ref) => const UnavailableAuthRepository());
