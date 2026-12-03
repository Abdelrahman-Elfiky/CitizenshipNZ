import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/buttons.dart';

/// Sign In and Create Account side by side, each half the width.
class AccountButtons extends StatelessWidget {
  const AccountButtons({super.key});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: AppButton(label: 'Sign In', kind: ButtonKind.secondary, compact: true, onPressed: () => context.push('/account/sign-in'))),
          const SizedBox(width: 12),
          Expanded(child: AppButton(label: 'Create Account', kind: ButtonKind.soft, compact: true, onPressed: () => context.push('/account/register'))),
        ]),
      );
}
