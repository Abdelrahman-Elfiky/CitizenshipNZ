/// A signed-in person, as the server describes them. There is no local-only "account": this exists only when a real
/// server has authenticated the person.
class AccountUser {
  const AccountUser({required this.id, required this.email, this.firstName = ''});
  final String id;
  final String email;
  final String firstName;

  factory AccountUser.fromJson(Map<String, dynamic> j) =>
      AccountUser(id: j['id'] as String, email: j['email'] as String, firstName: (j['firstName'] as String?) ?? '');
}

/// Guest Mode, or a real authenticated account. [busy] covers a request in flight.
class AuthState {
  const AuthState.guest({this.busy = false}) : user = null;
  const AuthState.signedIn(AccountUser this.user, {this.busy = false});
  final AccountUser? user;
  final bool busy;
  bool get isGuest => user == null;
}

enum AuthFailure { unavailable, invalidInput, invalidCredentials, emailInUse, network, server }

class AuthException implements Exception {
  const AuthException(this.failure);
  final AuthFailure failure;

  String get message => switch (failure) {
        AuthFailure.unavailable => "Account services aren't available yet. You can keep using the app as a guest; your details stay on this device.",
        AuthFailure.invalidInput => 'Please check the details and try again.',
        AuthFailure.invalidCredentials => "That email and password don't match.",
        AuthFailure.emailInUse => 'There is already an account for that email.',
        AuthFailure.network => "We couldn't connect. Check your internet connection and try again.",
        AuthFailure.server => 'Something went wrong on our side. Please try again later.',
      };

  @override
  String toString() => 'AuthException($failure)';
}

const minPasswordLength = 8;

String? validateAccountEmail(String value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(value.trim()) ? null : 'Enter a valid email address.';

String? validateNewPassword(String value) => value.length >= minPasswordLength ? null : 'Use at least $minPasswordLength characters.';
