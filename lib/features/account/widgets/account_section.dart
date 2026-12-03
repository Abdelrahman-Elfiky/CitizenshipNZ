import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/cards.dart';
import '../services/auth_controller.dart';
import 'account_buttons.dart';

/// The account block at the top of the Profile screen. Guest Mode: Sign In and Create Account in one row. Signed in
/// (only possible with a real server): the account and Sign out.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    if (user == null) {
      return const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Guest mode', style: AppText.label),
        SizedBox(height: 8),
        AccountButtons(),
      ]);
    }
    // Signed in does not mean synced: nothing claims that until a sync has really run.
    return GroupedList(children: [
      GroupedRow(icon: Icons.verified_user_outlined, title: 'Signed in', subtitle: user.email, showChevron: false),
      GroupedRow(icon: Icons.logout_rounded, title: 'Sign out', onTap: auth.busy ? null : () => ref.read(authProvider.notifier).signOut()),
    ]);
  }
}
