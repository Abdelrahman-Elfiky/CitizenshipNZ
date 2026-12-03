import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/pages.dart';
import '../models/account.dart';
import '../services/auth_controller.dart';
import '../services/auth_repository.dart';
import '../services/entry_choice.dart';

enum AccountForm { register, signIn, forgotPassword }

/// Create account, sign in and forgot password: one form with the fields each needs.
class AccountFormScreen extends ConsumerStatefulWidget {
  const AccountFormScreen({super.key, required this.form});
  final AccountForm form;

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _submitted = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _isRegister => widget.form == AccountForm.register;
  bool get _hasPassword => widget.form != AccountForm.forgotPassword;

  String? get _emailError => _submitted ? validateAccountEmail(_email.text) : null;
  String? get _passwordError {
    if (!_submitted || !_hasPassword) return null;
    if (_isRegister) return validateNewPassword(_password.text);
    return _password.text.isEmpty ? 'Enter your password.' : null;
  }

  void _back() => context.canPop() ? context.pop() : context.go('/profile');

  /// Leaves the first-launch welcome for setup, remembering the chosen mode.
  Future<void> _enter(String choice) async {
    await saveEntryChoice(ref.read(sharedPrefsProvider), choice);
    if (mounted) context.go('/onboarding');
  }

  String? get _confirmError {
    if (!_submitted || !_isRegister) return null;
    if (_confirm.text.isEmpty) return 'Enter the password again.';
    return _confirm.text == _password.text ? null : "The passwords don't match.";
  }

  Widget _eye(bool shown, String what, VoidCallback toggle) => IconButton(
        tooltip: shown ? 'Hide $what' : 'Show $what',
        icon: Icon(shown ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
        onPressed: () => setState(toggle),
      );

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _message = null;
    });
    if (_emailError != null || _passwordError != null || _confirmError != null) return;
    final auth = ref.read(authProvider.notifier);
    try {
      switch (widget.form) {
        case AccountForm.register:
          await auth.register(email: _email.text, password: _password.text, firstName: _name.text);
        case AccountForm.signIn:
          await auth.signIn(email: _email.text, password: _password.text);
        case AccountForm.forgotPassword:
          await auth.requestPasswordReset(_email.text);
      }
      if (!mounted) return;
      showToast(context, widget.form == AccountForm.forgotPassword ? 'If that email has an account, a reset link is on its way.' : "You're signed in.");
      if (widget.form != AccountForm.forgotPassword && needsAccountWelcome(ref.read(sharedPrefsProvider))) {
        await _enter('account');
      } else {
        _back();
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _message = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(authProvider).busy;
    final available = ref.watch(authRepositoryProvider).isAvailable;
    final (title, intro, action) = switch (widget.form) {
      AccountForm.register => ('Create account', 'An account will let you keep your details across devices. It is optional.', 'Create account'),
      AccountForm.signIn => ('Sign in', 'Sign in to your CitizenshipNZ account.', 'Sign in'),
      AccountForm.forgotPassword => ('Forgot password', "Enter your email and we'll send a link to reset your password.", 'Send reset link'),
    };
    return StackPage(
      title: title,
      children: [
        // Said up front, so nobody types a password expecting an account to be made.
        if (!available) Callout(title: 'Not available yet', child: Text(const AuthException(AuthFailure.unavailable).message, style: AppText.small)),
        Text(intro, style: AppText.body),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_isRegister) ...[
              const Text('FIRST NAME (OPTIONAL)', style: AppText.label),
              const SizedBox(height: 6),
              AppTextField(controller: _name, hint: 'For example, Sam', capitalization: TextCapitalization.words, action: TextInputAction.next),
              const SizedBox(height: 16),
            ],
            const Text('EMAIL', style: AppText.label),
            const SizedBox(height: 6),
            AppTextField(
              controller: _email,
              hint: 'name@example.com',
              keyboard: TextInputType.emailAddress,
              autocorrect: false,
              action: _hasPassword ? TextInputAction.next : TextInputAction.done,
              error: _emailError,
              onChanged: (_) => setState(() {}),
            ),
            if (_hasPassword) ...[
              const SizedBox(height: 16),
              const Text('PASSWORD', style: AppText.label),
              const SizedBox(height: 6),
              AppTextField(
                controller: _password,
                hint: _isRegister ? 'At least $minPasswordLength characters' : 'Your password',
                obscure: !_showPassword,
                suffix: _eye(_showPassword, 'password', () => _showPassword = !_showPassword),
                autocorrect: false,
                password: true,
                action: _isRegister ? TextInputAction.next : TextInputAction.done,
                error: _passwordError,
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (_isRegister) ...[
              const SizedBox(height: 16),
              const Text('CONFIRM PASSWORD', style: AppText.label),
              const SizedBox(height: 6),
              AppTextField(
                controller: _confirm,
                hint: 'Enter it again',
                obscure: !_showConfirm,
                suffix: _eye(_showConfirm, 'confirmation', () => _showConfirm = !_showConfirm),
                autocorrect: false,
                password: true,
                action: TextInputAction.done,
                error: _confirmError,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ]),
        ),
        if (_message != null) Semantics(liveRegion: true, child: Callout(kind: CalloutKind.cream, child: Text(_message!, style: AppText.small))),
        AppButton(label: action, loading: busy, onPressed: busy ? null : _submit),
        if (widget.form == AccountForm.signIn)
          AppButton(label: 'Forgot password?', kind: ButtonKind.ghost, onPressed: () => context.push('/account/forgot')),
        AppButton(
          label: 'Continue as a guest',
          kind: ButtonKind.ghost,
          // from the first-launch welcome this starts setup; from the app it simply goes back
          onPressed: () => needsAccountWelcome(ref.read(sharedPrefsProvider)) ? _enter('guest') : _back(),
        ),
      ],
    );
  }
}
