import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/pages.dart';
import '../services/auth_repository.dart';
import '../services/entry_choice.dart';
import '../widgets/account_buttons.dart';

/// Shown once, on a first launch: continue as a guest, sign in, or create an account. Styled like the setup screens.
class AccountWelcomeScreen extends ConsumerWidget {
  const AccountWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(authRepositoryProvider).isAvailable;
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.pageBg,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              decoration: const BoxDecoration(color: AppColors.nav, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
              padding: EdgeInsets.fromLTRB(AppSpace.xl, padding.top + AppSpace.xl, AppSpace.xl, AppSpace.xl),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ExcludeSemantics(
                  child: Container(
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: Image.asset('assets/brand/kiwi-logo-512.png', cacheWidth: 256, filterQuality: FilterQuality.medium),
                  ),
                ),
                const SizedBox(height: 14),
                Semantics(
                  label: 'CitizenshipNZ',
                  child: ExcludeSemantics(
                    child: Text.rich(
                      const TextSpan(children: [
                        TextSpan(text: 'Citizenship', style: TextStyle(color: Colors.white)),
                        TextSpan(text: 'NZ', style: TextStyle(color: Color(0xFF8FA2FF))),
                      ]),
                      style: AppText.hero.copyWith(fontSize: 28, letterSpacing: -0.6),
                    ),
                  ),
                ),
              ]),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxContentWidth),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xl, AppSpace.xl, AppSpace.xl + padding.bottom),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Semantics(header: true, child: const Text('Welcome', style: AppText.h1)),
                    const SizedBox(height: 8),
                    const Text('You can use everything as a guest. No account is needed, and your details stay on this device.', style: AppText.body),
                    const SizedBox(height: AppSpace.xl),
                    AppButton(
                      label: 'Continue as Guest',
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: () async {
                        await saveEntryChoice(ref.read(sharedPrefsProvider), 'guest');
                        if (context.mounted) context.go('/onboarding');
                      },
                    ),
                    const SizedBox(height: 12),
                    const AccountButtons(),
                    if (!available) ...[
                      const SizedBox(height: 12),
                      const Text("Accounts aren't available yet.", textAlign: TextAlign.center, style: AppText.small),
                    ],
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
