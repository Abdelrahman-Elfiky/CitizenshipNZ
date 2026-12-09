import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/site.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/services/dates.dart';
import '../../calculator/widgets/connection_card.dart';
import '../../profile/services/profile_state.dart';
import '../../newsletter/widgets/newsletter_auto_prompt.dart';
import '../services/eligibility.dart';
import '../widgets/eligibility_breakdown.dart';
import '../widgets/eligibility_hero.dart';

const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(calcViewProvider);
    final result = view.result;
    final name = ref.watch(profileProvider).firstName;
    final today = ref.watch(todayProvider);
    final todayDate = isValidIsoDate(today) ? isoToLocalDate(today) : DateTime.now();
    final kicker = '${_weekdayNames[todayDate.weekday - 1]} ${formatLong(dateToIso(todayDate))}';

    return Scaffold(
      body: TabPage(
        kicker: kicker,
        title: name.isEmpty ? 'Welcome back' : 'Hello, $name',
        children: [
          if (result == null && (view.status == CalcStatus.needsConnection || view.status == CalcStatus.checking))
            ConnectionRequiredCard(checking: view.status == CalcStatus.checking)
          else if (result == null)
            EmptyState(
              icon: Icons.event_busy_rounded,
              title: 'Add your residency date',
              message: 'We need the date your resident visa was granted to work out your eligibility.',
              actionLabel: 'Add residency date',
              onAction: () => context.push('/residency'),
            )
          else ...[
            const NewsletterAutoPrompt(),
            if (view.status == CalcStatus.saved) SavedResultBanner(savedAtIso: view.savedAtIso, stale: view.stale),
            Reveal(child: EligibilityHero(result: result)),
            const Reveal(index: 1, child: _QuickActions()),
            const SectionHeader('Eligibility breakdown', subtitle: 'Figures if you applied today'),
            EligibilityBreakdown(result: result),
            const _EstimateNote(),
          ],
          if (result == null) const _QuickActions(),
        ],
      ),
    );
  }
}

/// One line of estimate wording and a link, replacing the old large callout. The full legal sentence stays in the
/// breakdown details and the onboarding results.
class _EstimateNote extends StatelessWidget {
  const _EstimateNote();

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        'Calculated from your dates using the citizenship presence rules. Not an official decision. Confirm with the DIA presence calculator before you apply.',
        style: AppText.small.copyWith(color: AppColors.amber, height: 1.5),
      ),
      const SizedBox(height: 4),
      AppButton(
        label: 'Open DIA presence calculator',
        kind: ButtonKind.ghost,
        compact: true,
        fullWidth: false,
        icon: Icons.open_in_new_rounded,
        onPressed: () => openExternal(Site.diaPresenceCalculator),
      ),
    ]);
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final light = <(IconData, String, String, VoidCallback)>[
      (Icons.flight_takeoff_outlined, 'Travel history', 'View all trips', () => context.go('/history')),
      (Icons.home_work_outlined, 'Residency', 'Edit start date', () => context.push('/residency')),
      (Icons.checklist_rounded, 'Checklist', 'Documents to gather', () => context.push('/checklist')),
      (Icons.explore_outlined, 'Guides', 'Plain-English help', () => context.go('/guides')),
    ];
    Widget primary(IconData icon, String label, String caption, VoidCallback onTap) => Expanded(
          child: PressScale(
            onTap: onTap,
            semanticLabel: '$label. $caption',
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.nav, borderRadius: BorderRadius.circular(AppRadii.lg)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(AppRadii.md)),
                  child: Icon(icon, size: 22, color: Colors.white),
                ),
                const SizedBox(height: 16),
                Text(label, style: AppText.title.copyWith(color: Colors.white)),
                Text(caption, style: AppText.small.copyWith(fontSize: 12, color: AppColors.onDarkMuted)),
              ]),
            ),
          ),
        );
    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          primary(Icons.add_location_alt_outlined, 'Add a trip', 'Record time away', () => context.push('/trip')),
          const SizedBox(width: 12),
          primary(Icons.route_outlined, 'Plan a trip', 'See the impact first', () => context.push('/trip?planned=1')),
        ]),
      ),
      const SizedBox(height: 12),
      TileGrid(children: [
        for (final (icon, label, caption, onTap) in light)
          PressScale(
            onTap: onTap,
            semanticLabel: '$label. $caption',
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadii.lg), border: Border.all(color: AppColors.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Icon(icon, size: 24, color: AppColors.nav),
                const SizedBox(height: 14),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: AppText.title),
                  Text(caption, style: AppText.small.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ]),
            ),
          ),
      ]),
    ]);
  }
}
