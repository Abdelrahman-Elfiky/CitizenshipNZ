import 'package:flutter/material.dart';


/// What the person chose in the offline popup.
enum OfflineChoice { retry, continueOffline }

/// Shown when the website calculator cannot be reached. It stays until a button is pressed (no tap-outside or back).
/// [firstTime]: nothing calculated yet, so an internet connection is required; "Not now" only closes the popup and
/// leaves the connection-required message in place (no result is ever produced offline).
/// Returning people can "Continue offline" with their saved data, or retry.
Future<OfflineChoice> showOfflineDialog(BuildContext context, {required bool firstTime}) async {
  final choice = await showAdaptiveDialog<OfflineChoice>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog.adaptive(
        title: Text(firstTime ? 'Internet connection required' : "You're offline"),
        content: Text(firstTime
            ? 'An internet connection is required to work out your first eligibility result. Connect to the internet, then tap Retry.'
            : 'You can continue offline with your saved dates and last result, or connect to the internet to calculate again.'),
        actions: [
          _action(ctx, firstTime ? 'Not now' : 'Continue Offline', OfflineChoice.continueOffline),
          _action(ctx, firstTime ? 'Retry' : 'Connect to Internet', OfflineChoice.retry, primary: true),
        ],
      ),
    ),
  );
  return choice ?? OfflineChoice.continueOffline;
}

Widget _action(BuildContext ctx, String label, OfflineChoice value, {bool primary = false}) {
  final isIos = Theme.of(ctx).platform == TargetPlatform.iOS;
  final text = isIos ? label : label.toUpperCase();
  return TextButton(
    onPressed: () => Navigator.pop(ctx, value),
    child: Text(text, style: TextStyle(fontWeight: primary ? FontWeight.w700 : FontWeight.w500)),
  );
}
