import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../models/presence.dart';
import '../services/dates.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _dayMonth(String iso) {
  if (!isValidIsoDate(iso)) return iso;
  final d = isoToLocalDate(iso);
  return '${d.day} ${_mon[d.month - 1]}';
}

/// Day and month, with the year added when the trip crosses years so "26 Nov 2026 → 27 Nov 2034" is never read as one day.
String _tripTitle(Trip t) {
  if (!isValidIsoDate(t.departure) || !isValidIsoDate(t.returned)) return '${_dayMonth(t.departure)} → ${_dayMonth(t.returned)}';
  final a = isoToLocalDate(t.departure), b = isoToLocalDate(t.returned);
  if (a.year == b.year) return '${_dayMonth(t.departure)} → ${_dayMonth(t.returned)}';
  return '${_dayMonth(t.departure)} ${a.year} → ${_dayMonth(t.returned)} ${b.year}';
}

int _daysAway(Trip t) {
  final ok = isValidIsoDate(t.departure) && isValidIsoDate(t.returned) && toDayNumber(t.returned) >= toDayNumber(t.departure);
  return ok ? (toDayNumber(t.returned) - toDayNumber(t.departure) - 1).clamp(0, 100000) : 0;
}

/// A compact trip row: icon, "12 Jan → 26 Jan", days outside NZ, and visible Edit and Delete buttons. Rows are meant
/// to sit inside a [TripGroups] container (or any white rounded container).
class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.trip, required this.index, required this.issues, required this.onEdit, required this.onDelete});
  final Trip trip;
  final int index;
  final List<TripIssue> issues;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final away = _daysAway(trip);
    final planned = isValidIsoDate(trip.departure) && toDayNumber(trip.departure) > toDayNumber(todayIso());
    final worst = issues.where((i) => i.isError).firstOrNull ?? issues.firstOrNull;
    final isErr = worst?.isError ?? false;
    final n = index + 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
        child: Row(children: [
          Icon(planned ? Icons.route_outlined : Icons.flight_takeoff_outlined, size: 22, color: planned ? AppColors.brand : AppColors.nav),
          const SizedBox(width: 14),
          Expanded(
            child: Semantics(
              container: true,
              label: '${_dayMonth(trip.departure)} to ${_dayMonth(trip.returned)}, $away day${away == 1 ? '' : 's'} outside New Zealand${planned ? ', planned' : ''}',
              child: ExcludeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_tripTitle(trip), style: AppText.bodyStrong)),
                  const SizedBox(height: 2),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('$away day${away == 1 ? '' : 's'} outside NZ', style: AppText.small),
                    if (planned) const AppBadge('Planned', tone: Tone.brand),
                  ]),
                ]),
              ),
            ),
          ),
          _IconBtn(icon: Icons.edit_outlined, color: AppColors.brand, label: 'Edit trip $n', onTap: onEdit),
          _IconBtn(icon: Icons.delete_outline_rounded, color: AppColors.danger, label: 'Delete trip $n', onTap: onDelete),
        ]),
      ),
      if (worst != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.warning_amber_rounded, size: 16, color: isErr ? AppColors.danger : AppColors.warning),
            const SizedBox(width: 8),
            Expanded(child: Text(worst.message, style: AppText.small.copyWith(color: isErr ? AppColors.danger : AppColors.warning))),
          ]),
        ),
    ]);
  }
}

/// Trips grouped by the year of departure: a "2025 · 23 DAYS" header above one white rounded list per year.
/// [onDelete] should run the confirm dialog and the removal; swipe-to-delete reuses it.
class TripGroups extends StatelessWidget {
  const TripGroups({super.key, required this.trips, required this.issuesFor, required this.onEdit, required this.onDelete});
  final List<Trip> trips;
  final List<TripIssue> Function(Trip) issuesFor;
  final void Function(Trip) onEdit;
  final Future<void> Function(Trip) onDelete;

  @override
  Widget build(BuildContext context) {
    final groups = <(String, List<(int, Trip)>)>[];
    for (var i = 0; i < trips.length; i++) {
      final y = trips[i].departure.length >= 4 ? trips[i].departure.substring(0, 4) : '';
      if (groups.isEmpty || groups.last.$1 != y) groups.add((y, []));
      groups.last.$2.add((i, trips[i]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (year, rows) in groups) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8, left: 4),
          child: Text('$year · ${rows.fold<int>(0, (a, r) => a + _daysAway(r.$2))} DAYS', style: AppText.label.copyWith(color: AppColors.muted)),
        ),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadii.lg), border: Border.all(color: AppColors.line)),
          child: Column(children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const Padding(padding: EdgeInsets.only(left: 16), child: Divider(height: 1, thickness: 1, color: AppColors.line)),
              Dismissible(
                key: ValueKey('trip-${rows[r].$2.id}'),
                direction: DismissDirection.endToStart,
                confirmDismiss: (_) async {
                  await onDelete(rows[r].$2);
                  return false;
                },
                background: Container(color: AppColors.dangerSoft, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 24), child: const Icon(Icons.delete_outline_rounded, color: AppColors.danger)),
                child: ColoredBox(
                  color: AppColors.surface,
                  child: TripCard(trip: rows[r].$2, index: rows[r].$1, issues: issuesFor(rows[r].$2), onEdit: () => onEdit(rows[r].$2), onDelete: () => onDelete(rows[r].$2)),
                ),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.color, required this.label, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        semanticLabel: label,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: color)),
      );
}
