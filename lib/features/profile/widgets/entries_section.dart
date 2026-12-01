import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/progress.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calculator_state.dart';
import '../../calculator/services/dates.dart';
import '../../dashboard/services/eligibility.dart';

/// Every eligibility entry the person has created, with its result worked out on its own. The selected entry is the
/// one the dashboard, travel screens and widget show.
class EligibilityEntriesSection extends ConsumerWidget {
  const EligibilityEntriesSection({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, EligibilityEntry e) async {
    final ok = await confirmAction(
      context,
      title: 'Delete this entry?',
      message: 'This removes the entry for ${formatLong(e.visaIso)} and its ${e.trips.length} trip${e.trips.length == 1 ? '' : 's'}. Your other entries are not affected.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    if (ref.read(calculatorProvider.notifier).removeEntry(e.id)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('Entry deleted.'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(label: 'Undo', onPressed: () => ref.read(calculatorProvider.notifier).restoreEntry(e)),
        ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calc = ref.watch(calculatorProvider);
    final results = ref.watch(entryResultsProvider);
    final selectedId = calc.selected?.id;
    final notifier = ref.read(calculatorProvider.notifier);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader('Eligibility entries', subtitle: calc.entries.length > 1 ? 'Tap an entry to show it on your dashboard' : 'Each entry has its own residency date and trips'),
      const SizedBox(height: 12),
      if (calc.entries.isEmpty)
        const AppCard(child: Text('No entry yet. Add your residency date to see your eligibility.', style: AppText.small)),
      for (final e in calc.entries) ...[
        _EntryCard(
          entry: e,
          result: results[e.id],
          selected: e.id == selectedId,
          canDelete: calc.entries.length > 1,
          onSelect: () => notifier.selectEntry(e.id),
          onOpen: () => context.go('/dashboard'),
          onEdit: () => context.push('/residency'),
          onDelete: () => _delete(context, ref, e),
        ),
        const SizedBox(height: 10),
      ],
      AppButton(
        label: 'Add another entry',
        kind: ButtonKind.secondary,
        icon: Icons.add_rounded,
        onPressed: () => context.push('/residency?new=1'),
      ),
    ]);
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.result,
    required this.selected,
    required this.canDelete,
    required this.onSelect,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });
  final EligibilityEntry entry;
  final EligibilityResult? result;
  final bool selected;
  final bool canDelete;
  final VoidCallback onSelect;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get _status {
    final r = result;
    if (r == null) return 'Add a valid residency date';
    switch (r.status) {
      case EligibilityStatus.eligibleNow:
        return 'Eligible now';
      case EligibilityStatus.eligibleLater:
        return 'Earliest ${formatLong(r.earliestIso!)}';
      case EligibilityStatus.notFound:
        return 'No eligibility date found';
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = result;
    final progress = r == null ? 0.0 : eligibilityProgress(r);
    final days = r?.atToday.totalDays;
    final dur = reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 240);
    final tone = r?.status == EligibilityStatus.eligibleNow ? AppColors.success : AppColors.brand;
    return Semantics(
      container: true,
      selected: selected,
      button: !selected,
      label: 'Residency from ${formatLong(entry.visaIso)}. $_status.${days == null ? '' : ' $days of 1,350 days in New Zealand.'}${selected ? ' Showing on your dashboard.' : ' Tap to show on your dashboard.'}',
      child: AnimatedContainer(
        duration: dur,
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: selected ? AppColors.brand : AppColors.line, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          onTap: selected ? null : onSelect,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: AnimatedSize(
              duration: dur,
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: ExcludeSemantics(
                excluding: false,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? AppColors.brand : AppColors.faint),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Residency from ${formatShort(entry.visaIso)}', style: AppText.title)),
                    if (selected) const AppBadge('Active'),
                  ]),
                  const SizedBox(height: 6),
                  Text(_status, style: AppText.bodyStrong.copyWith(color: tone)),
                  const SizedBox(height: 8),
                  AppProgressBar(value: progress, color: tone, height: 8),
                  const SizedBox(height: 6),
                  Text(
                    days == null
                        ? 'Progress appears once the date is valid.'
                        : '${formatCount(days)} of ${formatCount(requiredTotalDays)} days in NZ today · ${entry.trips.length} trip${entry.trips.length == 1 ? '' : 's'}',
                    style: AppText.small.copyWith(fontSize: 12),
                  ),
                  if (selected) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      AppButton(label: 'View details', kind: ButtonKind.soft, compact: true, fullWidth: false, onPressed: onOpen),
                      AppButton(label: 'Edit date', kind: ButtonKind.ghost, compact: true, fullWidth: false, onPressed: onEdit),
                      if (canDelete) AppButton(label: 'Delete', kind: ButtonKind.danger, compact: true, fullWidth: false, onPressed: onDelete),
                    ]),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
