import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../calculator/models/api_calc.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calc_api.dart';
import '../../calculator/services/dates.dart';

/// "Your five-year presence timeline": the five 12-month blocks counted back from the day you apply, with the days
/// in New Zealand in each. The figures, ordering (oldest block first), status wording and explanation follow the
/// website's calculator (index.html: `blocksOnDate`, `renderTimeline`, `explainText`), which is the source of truth.
class PresenceTimelineCard extends StatefulWidget {
  const PresenceTimelineCard({super.key, required this.result});
  final EligibilityResult result;

  @override
  State<PresenceTimelineCard> createState() => _PresenceTimelineCardState();
}

class _PresenceTimelineCardState extends State<PresenceTimelineCard> {
  bool _onDate = true;

  List<Trip> _trips(EligibilityResult r) => [
        for (var i = 0; i < r.mergedTrips.length; i++)
          Trip(id: 'm$i', departure: r.mergedTrips[i].departure, returned: r.mergedTrips[i].returned),
      ];

  String _dayMonth(String iso) {
    final p = formatLong(iso).split(' ');
    return '${p[0]} ${p[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final eligibleNow = r.status == EligibilityStatus.eligibleNow;
    final earliest = r.earliestIso;
    final hasDate = earliest != null && !eligibleNow;
    final onDate = hasDate && _onDate;
    final trips = _trips(r);
    // The website calculator's blocks when they have arrived, otherwise the on-device engine's.
    final api = r.api;
    final tl = api != null ? _fromApi(api, onDate, onDate ? earliest : r.todayIso) : presenceTimeline(r.visaIso, trips, onDate ? earliest : r.todayIso, r.todayIso);
    final anyFuture = tl.blocks.any((b) => b.futureDays > 0);

    final intro = onDate
        ? 'Each 12-month block before you apply needs at least 240 days in New Zealand. These are your five blocks if you apply on ${formatLong(earliest)}.'
        : (eligibleNow
            ? 'Each 12-month block before you apply needs at least 240 days in New Zealand. These are your five blocks, counted back from today.'
            : "This is where you stand today, counted back from today. A block that's short now can still pass on your date, because the blocks move with the date you apply.");

    final spans = {for (final b in tl.blocks) '${_dayMonth(b.startIso)}|${_dayMonth(b.endIso)}'};
    final sameDays = spans.length == 1;

    String explain() {
      if (earliest == null && !eligibleNow) return '';
      final reason = api != null ? timelineReasonFromApi(api.reason) : timelineReason(r.visaIso, trips, earliest ?? r.todayIso, eligibleNow);
      switch (reason) {
        case TimelineReason.eligibleNow:
          return 'You meet the 1,350 day total and the 240 day minimum in every one of the five years. Confirm with the official DIA calculator before you submit.';
        case TimelineReason.oldestBlock:
          return 'Your date is set by the 4 years and 8 months point: the oldest of your five blocks needs 240 days as a resident. You reach 1,350 days earlier than this.';
        case TimelineReason.total:
          return 'Your travel means you reach the 1,350 day total on that date. That is what sets your earliest application, not the length of your residence.';
        case TimelineReason.blocks:
          return 'Your travel leaves one of the five blocks short of 240 days until that date. Waiting shifts the block boundaries so every year clears.';
      }
    }

    final why = explain();

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: const Text('Your five-year presence timeline', style: AppText.h3)),
        const SizedBox(height: 8),
        Text('${formatCount(tl.totalDays)} days in NZ${onDate ? ' by your date' : ''} (1,350 needed)',
            style: AppText.bodyStrong.copyWith(color: tl.totalDays >= requiredTotalDays ? AppColors.success : AppColors.text)),
        if (hasDate) ...[
          const SizedBox(height: 12),
          SegmentedTabs<bool>(
            value: onDate,
            options: const [(true, 'On your date'), (false, 'Today')],
            onChanged: (v) => setState(() => _onDate = v),
          ),
        ],
        const SizedBox(height: 10),
        Text(intro, style: AppText.small),
        const SizedBox(height: 16),
        for (var i = 0; i < tl.blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          _BlockRow(block: tl.blocks[i], onDate: onDate),
        ],
        if (sameDays) ...[
          const SizedBox(height: 14),
          Text('Each block runs from ${spans.first.split('|')[0]} to ${spans.first.split('|')[1]}.', style: AppText.small.copyWith(fontSize: 12)),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 6, children: [
          _LegendDot(color: AppColors.success, label: anyFuture ? 'In New Zealand so far' : 'Days in New Zealand'),
          if (anyFuture) _LegendDot(color: AppColors.success.withOpacity(0.35), label: 'Still to come'),
          const _LegendDot(color: AppColors.text, label: '240 day minimum', marker: true),
        ]),
        if (why.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(why, style: AppText.small.copyWith(color: AppColors.body, height: 1.5)),
        ],
      ]),
    );
  }
}

PresenceTimeline _fromApi(ApiCalc a, bool onDate, String applicationIso) {
  final blocks = onDate ? a.blocksAtEarliest : a.blocksToday;
  return PresenceTimeline(
    applicationIso: applicationIso,
    totalDays: onDate ? a.totalAtEarliest : a.totalToday,
    blocks: [
      for (final b in blocks)
        TimelineBlock(
            startIso: b.startIso,
            endIso: b.endIso,
            daysInNZ: b.days,
            pastDays: b.past > b.days ? b.days : b.past,
            notResidentYet: b.notYet),
    ],
  );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label, this.marker = false});
  final Color color;
  final String label;
  final bool marker;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        marker
            ? Container(width: 2, height: 12, color: color)
            : Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: AppText.small.copyWith(fontSize: 12))),
      ]);
}

class _BlockRow extends StatelessWidget {
  const _BlockRow({required this.block, required this.onDate});
  final TimelineBlock block;
  final bool onDate;

  @override
  Widget build(BuildContext context) {
    final b = block;
    final period = '${formatShort(b.startIso)} to ${formatShort(b.endIso)}';
    final Tone tone;
    final String badge;
    if (b.notResidentYet) {
      tone = Tone.neutral;
      badge = 'Not resident yet';
    } else if (!b.met) {
      tone = onDate ? Tone.danger : Tone.warning;
      badge = '${formatCount(b.stillNeeded)} short';
    } else if (b.done) {
      tone = Tone.success;
      badge = 'Met';
    } else {
      tone = Tone.brand;
      badge = 'On track';
    }
    final color = b.notResidentYet || b.met ? AppColors.success : (onDate ? AppColors.danger : AppColors.warning);
    final days = b.notResidentYet ? 0 : b.daysInNZ;
    final still = b.notResidentYet ? 'n/a' : '${formatCount(b.stillNeeded)} days';
    final label = '$period. $days of $requiredDaysPerBlock days in New Zealand. '
        '${b.futureDays > 0 ? '${b.pastDays} so far, ${b.futureDays} still to come. ' : ''}Still needed: $still. $badge.';
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(period, style: AppText.bodyStrong.copyWith(fontSize: 14))),
            const SizedBox(width: 8),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: AppBadge(badge, tone: tone))),
          ]),
          const SizedBox(height: 8),
          _PresenceBar(past: b.notResidentYet ? 0 : b.pastDays, future: b.notResidentYet ? 0 : b.futureDays, color: color),
          const SizedBox(height: 6),
          Wrap(alignment: WrapAlignment.spaceBetween, runAlignment: WrapAlignment.spaceBetween, spacing: 12, children: [
            Text('$days / $requiredDaysPerBlock days in NZ', style: AppText.small.copyWith(fontSize: 12, color: AppColors.text)),
            Text('Still needed: $still', style: AppText.small.copyWith(fontSize: 12)),
          ]),
        ]),
      ),
    );
  }
}

/// A year-long bar (365 days) with the days so far in solid colour, the days still to come lighter, and a mark at 240.
class _PresenceBar extends StatelessWidget {
  const _PresenceBar({required this.past, required this.future, required this.color});
  final int past;
  final int future;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        final pastF = (past / 365).clamp(0.0, 1.0);
        final futF = (future / 365).clamp(0.0, 1.0 - pastF);
        return SizedBox(
          height: 14,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              right: 0,
              top: 2,
              height: 10,
              child: DecoratedBox(decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(99))),
            ),
            Positioned(
              left: 0,
              top: 2,
              height: 10,
              width: w * pastF,
              child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99))),
            ),
            if (futF > 0)
              Positioned(
                left: w * pastF,
                top: 2,
                height: 10,
                width: w * futF,
                child: DecoratedBox(decoration: BoxDecoration(color: color.withOpacity(0.35), borderRadius: BorderRadius.circular(99))),
              ),
            Positioned(left: w * 240 / 365 - 1, top: 0, height: 14, width: 2, child: const ColoredBox(color: AppColors.text)),
          ]),
        );
      });
}
