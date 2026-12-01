import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/services/calculator_state.dart';
import '../../calculator/services/dates.dart';
import '../services/profile_state.dart';
import '../widgets/entries_section.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<void> _reset() async {
    final ok = await confirmAction(
      context,
      title: 'Reset profile?',
      message: 'This removes your residency date, trips, checklist progress and profile from this device, and takes you back to setup. It cannot be undone.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (ok && mounted) {
      ref.read(profileProvider.notifier).resetAll();
      context.go('/onboarding');
    }
  }

  /// Edit one detail in a bottom sheet (same validation and save path as the old always-open form).
  Future<void> _edit({required String title, required String initial, required String hint, required TextInputType keyboard, TextCapitalization capitalization = TextCapitalization.none, String? Function(String)? validate, required void Function(String) save}) async {
    final controller = TextEditingController(text: initial);
    var showError = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.paddingOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.h2),
            const SizedBox(height: 14),
            AppTextField(
              controller: controller,
              hint: hint,
              capitalization: capitalization,
              keyboard: keyboard,
              autocorrect: keyboard != TextInputType.emailAddress,
              action: TextInputAction.done,
              error: showError ? validate?.call(controller.text) : null,
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Save',
              onPressed: () {
                final err = validate?.call(controller.text);
                if (err != null) {
                  setSheet(() => showError = true);
                  return;
                }
                save(controller.text);
                Navigator.of(ctx).pop();
                showToast(context, 'Saved on this device.');
              },
            ),
          ]),
        ),
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calc = ref.watch(calculatorProvider);
    final profile = ref.watch(profileProvider);
    final name = profile.firstName;
    final email = profile.email;
    return Scaffold(
      body: TabPage(
        kicker: 'Profile',
        title: name.isEmpty ? 'Your profile' : name,
        children: [
          Reveal(
            child: Row(children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: AppColors.nav, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: name.isEmpty ? const Icon(Icons.person_outline_rounded, color: Colors.white, size: 26) : Text(name.characters.first.toUpperCase(), style: AppText.h2.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.brandSoft, borderRadius: BorderRadius.circular(99)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.brand),
                      const SizedBox(width: 6),
                      Text('Stored on this device', style: AppText.bodyStrong.copyWith(fontSize: 13, color: AppColors.brand)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
          Reveal(
            index: 1,
            child: GroupedList(children: [
              GroupedRow(
                icon: Icons.home_work_outlined,
                title: 'Residency',
                value: calc.visaIso.isEmpty ? 'Not set' : formatShort(calc.visaIso),
                trailing: const Icon(Icons.edit_outlined, size: 20, color: AppColors.brand),
                onTap: () => context.push('/residency'),
              ),
              GroupedRow(
                icon: Icons.person_outline_rounded,
                title: 'First name',
                value: name.isEmpty ? 'Add' : name,
                trailing: const Icon(Icons.edit_outlined, size: 20, color: AppColors.brand),
                onTap: () => _edit(
                  title: 'First name',
                  initial: name,
                  hint: 'Optional',
                  keyboard: TextInputType.name,
                  capitalization: TextCapitalization.words,
                  save: (v) => ref.read(profileProvider.notifier).setDetails(firstName: v, email: email),
                ),
              ),
              GroupedRow(
                icon: Icons.mail_outline_rounded,
                title: 'Email',
                value: email.isEmpty ? 'Add' : email,
                trailing: const Icon(Icons.edit_outlined, size: 20, color: AppColors.brand),
                onTap: () => _edit(
                  title: 'Email',
                  initial: email,
                  hint: 'Optional',
                  keyboard: TextInputType.emailAddress,
                  validate: validateEmail,
                  save: (v) => ref.read(profileProvider.notifier).setDetails(firstName: name, email: v),
                ),
              ),
            ]),
          ),
          const Reveal(index: 2, child: EligibilityEntriesSection()),
          Reveal(
            index: 3,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader('More'),
              const SizedBox(height: 12),
              GroupedList(children: [
                GroupedRow(icon: Icons.checklist_rounded, title: 'Document checklist', subtitle: 'Everything to gather before you apply', onTap: () => context.push('/checklist')),
                GroupedRow(icon: Icons.settings_outlined, title: 'Settings', onTap: () => context.push('/settings')),
                GroupedRow(icon: Icons.info_outline_rounded, title: 'About', onTap: () => context.push('/about')),
                GroupedRow(icon: Icons.mail_outline_rounded, title: 'Contact', onTap: () => context.push('/contact')),
                GroupedRow(icon: Icons.link_rounded, title: 'Helpful links', onTap: () => context.push('/links')),
                GroupedRow(icon: Icons.shield_outlined, title: 'Privacy Policy', onTap: () => context.push('/privacy')),
                GroupedRow(icon: Icons.description_outlined, title: 'Terms and Conditions', onTap: () => context.push('/terms')),
              ]),
            ]),
          ),
          Center(
            child: PressScale(
              onTap: _reset,
              semanticLabel: 'Reset profile and start again',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Text('Reset profile and start again', style: AppText.bodyStrong.copyWith(color: AppColors.danger)),
              ),
            ),
          ),
          const IndependenceNotice(compact: true),
        ],
      ),
    );
  }
}
