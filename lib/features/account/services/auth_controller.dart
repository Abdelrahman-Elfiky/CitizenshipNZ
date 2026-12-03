import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/account.dart';
import 'auth_repository.dart';

/// Authentication logic, kept out of the screens. Signing in or out never touches the data stored on the device.
class AuthController extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    if (ref.watch(authRepositoryProvider).isAvailable) Future.microtask(_restore);
    return const AuthState.guest();
  }

  Future<void> _restore() async {
    try {
      final user = await _repo.restore();
      if (user != null) state = AuthState.signedIn(user);
    } on AuthException {
      // offline or expired: stay in Guest Mode, everything local keeps working
    }
  }

  Future<T> _run<T>(Future<T> Function() action) async {
    final before = state;
    state = before.user == null ? const AuthState.guest(busy: true) : AuthState.signedIn(before.user!, busy: true);
    try {
      return await action();
    } finally {
      if (state.busy) state = before;
    }
  }

  Future<void> register({required String email, required String password, String firstName = ''}) {
    if (validateAccountEmail(email) != null || validateNewPassword(password) != null) {
      return Future.error(const AuthException(AuthFailure.invalidInput));
    }
    return _run(() async => state = AuthState.signedIn(await _repo.register(email: email.trim(), password: password, firstName: firstName.trim())));
  }

  Future<void> signIn({required String email, required String password}) {
    if (validateAccountEmail(email) != null || password.isEmpty) {
      return Future.error(const AuthException(AuthFailure.invalidInput));
    }
    return _run(() async => state = AuthState.signedIn(await _repo.signIn(email: email.trim(), password: password)));
  }

  Future<void> requestPasswordReset(String email) {
    if (validateAccountEmail(email) != null) return Future.error(const AuthException(AuthFailure.invalidInput));
    return _run(() => _repo.requestPasswordReset(email.trim()));
  }

  Future<void> signOut() => _run(() async {
        await _repo.signOut();
        state = const AuthState.guest();
      });
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
