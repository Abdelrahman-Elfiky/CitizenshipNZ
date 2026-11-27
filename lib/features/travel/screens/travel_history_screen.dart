import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calculator_state.dart';
import '../../calculator/widgets/trip_actions.dart';
import '../../calculator/widgets/trip_card.dart';
import '../../dashboard/services/eligibility.dart';
import '../../profile/services/profile_state.dart';

class TravelHistoryScreen extends ConsumerWidget {
  const TravelHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calc = ref.watch(calculatorProvider);
    final today = ref.watch(todayProvider);
    final result = ref.watch(eligibilityProvider);
    final noTravel = ref.watch(profileProvider).noTravel;
    final issues = validateTrips(calc.visaIso, calc.trips);
    final past = [
      for (final t in calc.trips)
        if (!isPlannedTrip(t, today)) t
    ]..sort((a, b) => b.departure.compareTo(a.departure));
    final plannedCount = calc.trips.length - past.length;
    final window = result == null ? null : daysOutsideInWindow(result.atToday);

    return Scaffold(
      body: TabPage(
        kicker: 'Travel history',
        title: 'Time outside New Zealand',
        subtitle:
            'Every trip is counted when your eligibility date is worked out.',
        children: [
          Reveal(
            child: AppCard(
              child: Row(children: [
                Expanded(
                    child: _Stat(
                        value: '${past.length}', label: 'Trips recorded')),
                Container(width: 1, height: 44, color: AppColors.line),
                Expanded(
                    child: _Stat(
                        value: window == null ? '-' : '$window',
                        label: 'Days outside NZ\nin your 5-year window')),
              ]),
            ),
          ),
          AppButton(
              label: 'Add a trip',
              icon: Icons.add_rounded,
              onPressed: () => context.push('/trip')),
          if (past.isEmpty)
            EmptyState(
              icon: Icons.flight_land_rounded,
              title: noTravel
                  ? 'No travel outside New Zealand'
                  : 'No trips recorded yet',
              message: noTravel
                  ? 'You told us you have not travelled since your residency began. Add a trip if that changes.'
                  : 'Add trips outside New Zealand to keep your eligibility date accurate.',
            )
          else
            TripGroups(
              trips: past,
              issuesFor: (t) => [
                for (final x in issues)
                  if (x.tripId == t.id) x
              ],
              onEdit: (t) => context.push('/trip?id=${t.id}'),
              onDelete: (t) => deleteTripWithUndo(context, ref, t),
            ),
          if (plannedCount > 0)
            AppCard(
              kind: CardKind.brand,
              onTap: () => context.go('/planner'),
              child: Row(children: [
                const Icon(Icons.event_note_rounded, color: AppColors.brand),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(
                        '$plannedCount planned trip${plannedCount == 1 ? '' : 's'} in the Travel Planner',
                        style: AppText.bodyStrong)),
                const Icon(Icons.chevron_right_rounded, color: AppColors.brand),
              ]),
            ),
          const Text(
              'Trips that overlap are merged so each day is counted once.',
              style: AppText.small),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: AppText.h1.copyWith(color: AppColors.brand)),
        const SizedBox(height: 2),
        Text(label,
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(fontSize: 12, height: 1.3)),
      ]);
}
