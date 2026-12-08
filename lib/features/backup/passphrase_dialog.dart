import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'backup_codec.dart';

/// Asks for a new passphrase, typed twice. Null when cancelled.
Future<String?> askNewPassphrase(BuildContext context) => _ask(context, const _PassphraseDialog(create: true));

/// Asks for the passphrase of a file being restored. Null when cancelled.
Future<String?> askPassphrase(BuildContext context, {bool wrong = false}) => _ask(context, _PassphraseDialog(wrong: wrong));

Future<String?> _ask(BuildContext context, Widget dialog) =>
    showDialog<String>(context: context, barrierDismissible: false, builder: (_) => dialog);

class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({this.create = false, this.wrong = false});
  final bool create;
  final bool wrong;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  late String? _error = widget.wrong ? 'That passphrase is wrong, or the file is damaged.' : null;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _first.text;
    String? error;
    if (widget.create && value.length < minPassphraseLength) {
      error = 'Use at least $minPassphraseLength characters.';
    } else if (widget.create && value != _second.text) {
      error = 'The two passphrases do not match.';
    } else if (value.isEmpty) {
      error = 'Enter the passphrase.';
    }
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, value);
  }

  // No autofill, suggestions or keyboard learning: the passphrase is not kept anywhere.
  Widget _field(TextEditingController controller, String label, {bool autofocus = false}) => TextField(
        controller: controller,
        autofocus: autofocus,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        autofillHints: null,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (_) => _submit(),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.create ? 'Protect your backup' : 'Enter the passphrase'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.create
              ? 'Choose a passphrase of at least $minPassphraseLength characters. The app does not store it. If you forget it, this backup cannot be restored.'
              : 'This backup is encrypted.'),
          const SizedBox(height: 8),
          _field(_first, 'Passphrase', autofocus: true),
          if (widget.create) _field(_second, 'Type it again'),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _submit, child: Text(widget.create ? 'Continue' : 'Unlock')),
        ],
      );
}
