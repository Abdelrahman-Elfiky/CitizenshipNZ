import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/pages.dart';
import '../../backup/backup_section.dart';
import '../../backup/backup_service.dart' show backupSupported;
import '../../calculator/services/calculator_state.dart';
import '../../checklist/services/checklist_state.dart';
import '../../profile/services/profile_state.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _clear(BuildContext context,
      {required String title,
      required String message,
      required String confirmLabel,
      required VoidCallback action,
      required String done}) async {
    final ok = await confirmAction(context,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        destructive: true);
    if (ok) {
      action();
      if (context.mounted) showToast(context, done);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(contentProvider).requireValue;
    final calc = ref.watch(calculatorProvider);
    final cl = ref.watch(checklistProvider);
    final progress = overallProgress(content.checklist, cl.method, cl.checked);
    final calcN = ref.read(calculatorProvider.notifier);
    final clN = ref.read(checklistProvider.notifier);

    return StackPage(
      title: 'Settings',
      gap: 20,
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionHeader('Notifications'),
          const SizedBox(height: 12),
          AppCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.notifications_off_outlined,
                  color: AppColors.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  "This app does not send notifications and has no notification settings. Email updates are optional: you can sign up from the Contact screen, and nothing is sent unless you do.",
                  style: AppText.small
                      .copyWith(color: AppColors.body, height: 1.5),
                ),
              ),
            ]),
          ),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionHeader('Your data on this device',
              subtitle:
                  'Saved on this device. It is sent to citizenshipnz.com only if you ask for email reminders.'),
          const SizedBox(height: 12),
          AppCard(
            child: Column(children: [
              _Row('Resident visa date',
                  calc.visaIso.isEmpty ? 'None' : 'Saved'),
              const SizedBox(height: 8),
              _Row('Trips', '${calc.trips.length}'),
              const SizedBox(height: 8),
              _Row('Checklist items ticked',
                  '${progress.done} of ${progress.total}'),
            ]),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: 'Clear residency and trips',
            kind: ButtonKind.secondary,
            onPressed: () => _clear(context,
                title: 'Clear residency and trips?',
                message:
                    'Removes your saved resident visa date and trips from this device. Your dashboard will ask for them again.',
                confirmLabel: 'Clear',
                action: calcN.reset,
                done: 'Residency and trips cleared.'),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: 'Clear checklist progress',
            kind: ButtonKind.secondary,
            onPressed: () => _clear(context,
                title: 'Clear checklist progress?',
                message: 'Unticks every item and removes your notes.',
                confirmLabel: 'Clear',
                action: clN.clear,
                done: 'Checklist progress cleared.'),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: 'Clear all local data',
            kind: ButtonKind.danger,
            icon: Icons.delete_sweep_outlined,
            onPressed: () => _clear(context,
                title: 'Clear all local data?',
                message:
                    'Removes your profile, residency date, trips, checklist progress and notes from this device, and takes you back to the start. It cannot be undone.',
                confirmLabel: 'Clear all', action: () {
              ref.read(profileProvider.notifier).resetAll();
              context.go('/onboarding');
            }, done: 'All local data cleared.'),
          ),
        ]),
        if (backupSupported) const BackupSection(),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionHeader('Legal'),
          const SizedBox(height: 12),
          ListRow(
              icon: Icons.shield_outlined,
              title: 'Privacy Policy',
              onTap: () => context.push('/privacy')),
          const SizedBox(height: 12),
          ListRow(
              icon: Icons.description_outlined,
              title: 'Terms and Conditions',
              onTap: () => context.push('/terms')),
        ]),
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeader('App information'),
          SizedBox(height: 12),
          AppCard(
            child: Column(children: [
              _Row('App', 'CitizenshipNZ mobile'),
              SizedBox(height: 8),
              _Row('Version', '1.0.0'),
              SizedBox(height: 8),
              _Row('Content', 'Bundled from citizenshipnz.com'),
            ]),
          ),
          SizedBox(height: 12),
          Text(
              'CitizenshipNZ is an independent information platform, not the Department of Internal Affairs or the NZ Government.',
              style: AppText.small),
        ]),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(child: Text(label, style: AppText.body)),
        const SizedBox(width: 12),
        Flexible(
            child: Text(value,
                textAlign: TextAlign.end, style: AppText.bodyStrong)),
      ]);
}
