import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../calculator/services/calculator_state.dart';
import '../../checklist/services/checklist_state.dart';
import '../../practice_test/services/quiz_state.dart';

const _storeKey = 'cnz.profile.v1';

final RegExp _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// Returns an error message for an email address, or null if empty (optional) or valid.
String? validateEmail(String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  return _emailRe.hasMatch(v)
      ? null
      : 'Enter a valid email address, or leave it blank.';
}

/// The user's local profile. Nothing here is sent anywhere; no account exists.
class ProfileState {
  const ProfileState(
      {this.onboarded = false,
      this.firstName = '',
      this.email = '',
      this.noTravel = false});
  final bool onboarded;
  final String firstName;
  final String email;

  /// The user said they have not travelled outside New Zealand since their visa.
  final bool noTravel;

  ProfileState copyWith(
          {bool? onboarded,
          String? firstName,
          String? email,
          bool? noTravel}) =>
      ProfileState(
        onboarded: onboarded ?? this.onboarded,
        firstName: firstName ?? this.firstName,
        email: email ?? this.email,
        noTravel: noTravel ?? this.noTravel,
      );
}

class ProfileNotifier extends Notifier<ProfileState> {
  @override
  ProfileState build() {
    final raw = ref.read(sharedPrefsProvider).getString(_storeKey);
    if (raw == null) return const ProfileState();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return ProfileState(
        onboarded: j['onboarded'] == true,
        firstName: (j['firstName'] as String?) ?? '',
        email: (j['email'] as String?) ?? '',
        noTravel: j['noTravel'] == true,
      );
    } catch (_) {
      return const ProfileState();
    }
  }

  void _set(ProfileState s) {
    state = s;
    ref.read(sharedPrefsProvider).setString(
          _storeKey,
          jsonEncode({
            'onboarded': s.onboarded,
            'firstName': s.firstName,
            'email': s.email,
            'noTravel': s.noTravel
          }),
        );
  }

  void setNoTravel(bool v) => _set(state.copyWith(noTravel: v));
  void setDetails({required String firstName, required String email}) =>
      _set(state.copyWith(firstName: firstName.trim(), email: email.trim()));
  void completeOnboarding() => _set(state.copyWith(onboarded: true));

  /// Clears the profile, residency, trips and checklist; onboarding will show again.
  void resetAll() {
    ref.read(calculatorProvider.notifier).reset();
    ref.read(checklistProvider.notifier).clear();
    ref.read(quizProvider.notifier).discard();
    state = const ProfileState();
    ref.read(sharedPrefsProvider).remove(_storeKey);
  }
}

final profileProvider =
    NotifierProvider<ProfileNotifier, ProfileState>(ProfileNotifier.new);
