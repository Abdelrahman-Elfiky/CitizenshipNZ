import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calculator_state.dart';
import '../../calculator/services/dates.dart';
import '../../calculator/widgets/connection_card.dart';
import '../../calculator/widgets/trip_card.dart';
import '../../dashboard/services/eligibility.dart';

String _shift(int? d) {
  if (d == null) return 'Impact unavailable';
  if (d == 0) return 'No change to your date';
  return d > 0
      ? 'Delays your date by $d day${d == 1 ? '' : 's'}'
      : 'Brings your date forward by ${-d} day${d == -1 ? '' : 's'}';
}

/// Future trips, with the effect each one has on the earliest eligibility date.
class TravelPlannerScreen extends ConsumerWidget {
  const TravelPlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calc = ref.watch(calculatorProvider);
    final today = ref.watch(todayProvider);
    final result = ref.watch(eligibilityProvider);
    final issues = validateTrips(calc.visaIso, calc.trips);
    final planned = [
      for (final t in calc.trips)
        if (isPlannedTrip(t, today)) t
    ]..sort((a, b) => a.departure.compareTo(b.departure));
    final past = [
      for (final t in calc.trips)
        if (!isPlannedTrip(t, today)) t
    ];
    final hasVisa = result != null;

    // Date with no planned trips vs with all of them (same engine as the dashboard).
    var baseline = hasVisa
        ? findEarliestDate(calc.visaIso, past, today).earliestIso
        : null;
    final withAll = result?.earliestIso;
    // The website calculator answers all of this in one request; until it does (or if it cannot) the local figures stand.
    PlannerApi? api;
    var needsConnection = false;
    var checking = false;
    if (hasVisa && planned.isNotEmpty && ref.watch(calcApiProvider).enabled) {
      final req = plannerRequest(calc.visaIso, calc.trips, planned);
      final av = req == null ? null : ref.watch(apiCalcProvider((body: req.body, today: today)));
      final r = av?.valueOrNull;
      if (req != null && r != null) api = plannerFromApi(r, req.index);
      if (api == null) {
        checking = av?.isLoading ?? false;
        needsConnection = !checking;
      }
    }
    if (api != null) baseline = api.baseline;
    final totalShift = (baseline != null && withAll != null)
        ? toDayNumber(withAll) - toDayNumber(baseline)
        : null;

    return Scaffold(
      body: TabPage(
        kicker: 'Travel planner',
        title: 'Plan before you book',
        subtitle:
            'See how a future trip would change your earliest eligibility date.',
        children: [
          AppButton(
              label: 'Plan a future trip',
              icon: Icons.add_rounded,
              onPressed: hasVisa
                  ? () => context.push('/trip?planned=1')
                  : () => context.push('/residency')),
          if (!hasVisa)
            const Callout(
                child: Text(
                    'Add your residency date first so the planner can work out the impact.',
                    style: AppText.small))
          else if (planned.isEmpty)
            const EmptyState(
                icon: Icons.event_available_rounded,
                title: 'No trips planned',
                message:
                    'Add a trip you are thinking about. We will show how it would move your date before you commit.')
          else if (needsConnection || checking)
            ConnectionRequiredCard(
                checking: checking,
                message: 'Working out how a trip changes your date needs an internet connection. Your planned trips are saved on this phone. Connect and try again.')
          else ...[
            Reveal(
              child: AppCard(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('WITH YOUR PLANNED TRIPS',
                          style: AppText.label),
                      const SizedBox(height: 6),
                      Text(
                          withAll == null
                              ? 'No date found'
                              : formatLong(withAll),
                          style: AppText.h1.copyWith(fontSize: 24)),
                      const SizedBox(height: 4),
                      if (baseline != null)
                        Text('Without them: ${formatLong(baseline)}',
                            style: AppText.small),
                      const SizedBox(height: 10),
                      AppBadge(_shift(totalShift),
                          tone: (totalShift ?? 0) > 0
                              ? Tone.warning
                              : Tone.success),
                    ]),
              ),
            ),
            for (var i = 0; i < planned.length; i++)
              _PlannedTrip(
                trip: planned[i],
                index: i,
                issues: [
                  for (final x in issues)
                    if (x.tripId == planned[i].id) x
                ],
                impact: api != null && api.without.containsKey(planned[i].id)
                    ? (
                        without: api.without[planned[i].id],
                        withTrip: api.withAll,
                        deltaDays: (api.without[planned[i].id] != null && api.withAll != null)
                            ? toDayNumber(api.withAll!) - toDayNumber(api.without[planned[i].id]!)
                            : null,
                      )
                    : impactOfTrip(
                        calc.visaIso,
                        [
                          for (final t in calc.trips)
                            if (t.id != planned[i].id) t
                        ],
                        planned[i],
                        today),
                onDelete: () async {
                  final ok = await confirmAction(context,
                      title: 'Remove planned trip?',
                      message:
                          'Your eligibility date will be recalculated without it.',
                      confirmLabel: 'Remove',
                      destructive: true);
                  if (ok) {
                    ref
                        .read(calculatorProvider.notifier)
                        .removeTrip(planned[i].id);
                  }
                },
              ),
          ],
          const Text(
              'Planned trips count as days outside New Zealand from their departure date. Remove a trip if your plans change.',
              style: AppText.small),
        ],
      ),
    );
  }
}

class _PlannedTrip extends StatelessWidget {
  const _PlannedTrip(
      {required this.trip,
      required this.index,
      required this.issues,
      required this.impact,
      required this.onDelete});
  final Trip trip;
  final int index;
  final List<TripIssue> issues;
  final ({String? without, String? withTrip, int? deltaDays}) impact;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final d = impact.deltaDays;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TripCard(
          trip: trip,
          index: index,
          issues: issues,
          onEdit: () => context.push('/trip?id=${trip.id}&planned=1'),
          onDelete: onDelete),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(children: [
          Icon(
              (d ?? 0) > 0
                  ? Icons.trending_up_rounded
                  : Icons.check_circle_outline_rounded,
              size: 18,
              color: (d ?? 0) > 0 ? AppColors.warning : AppColors.success),
          const SizedBox(width: 8),
          Expanded(
              child: Text('This trip alone: ${_shift(d)}',
                  style: AppText.small.copyWith(
                      color:
                          (d ?? 0) > 0 ? AppColors.warning : AppColors.success,
                      fontWeight: FontWeight.w600))),
        ]),
      ),
    ]));
  }
}
