import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../../core/widgets/progress.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/dates.dart';
import '../services/eligibility.dart';

String _n(int v) =>
    v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// Green when complete, amber when outstanding.
Color _tone(bool done) => done ? AppColors.success : AppColors.warning;

class _RequirementRow extends StatelessWidget {
  const _RequirementRow(
      {required this.title,
      required this.value,
      required this.fraction,
      required this.done,
      this.caption,
      this.subtitle});
  final String title;
  final String value;
  final double fraction;
  final bool done;
  final String? caption;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = _tone(done);
    return Semantics(
      container: true,
      label:
          '$title. $value. ${done ? 'Complete' : 'Outstanding'}.${caption == null ? '' : ' $caption'}',
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(done ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 20, color: c),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.bodyStrong),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: AppText.small.copyWith(fontSize: 12)),
                  ]),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(value,
                      style: AppText.bodyStrong.copyWith(color: c))),
            ),
          ]),
          const SizedBox(height: 8),
          AppProgressBar(value: fraction, color: c, height: 9),
          if (caption != null)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(caption!,
                    style: AppText.small.copyWith(fontSize: 12))),
        ]),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.label, required this.value, this.color = AppColors.text, this.tint = AppColors.brand});
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.field, borderRadius: BorderRadius.circular(AppRadii.md), border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: tint.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 16, color: tint),
          ),
          const SizedBox(height: 8),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: AppText.h2.copyWith(color: color, fontWeight: FontWeight.w800))),
          const SizedBox(height: 2),
          Text(label, style: AppText.small.copyWith(fontSize: 12, height: 1.3)),
        ]),
      );
}

/// Card header: tinted icon chip, title and a status badge.
class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.icon, required this.title, required this.badge, required this.done});
  final IconData icon;
  final String title;
  final String badge;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = _tone(done);
    return Row(children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(AppRadii.md)),
        child: Icon(icon, size: 22, color: c),
      ),
      const SizedBox(width: 12),
      Expanded(flex: 3, child: Text(title, style: AppText.h3)),
      const SizedBox(width: 8),
      Flexible(
        flex: 2,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: AppBadge(badge, tone: done ? Tone.success : Tone.warning)),
      ),
    ]);
  }
}

/// Presence totals and the five annual blocks, from the same engine as the calculator. Figures are for applying today.
class EligibilityBreakdown extends StatelessWidget {
  const EligibilityBreakdown({super.key, required this.result});
  final EligibilityResult result;

  @override
  Widget build(BuildContext context) {
    final p = result.atToday;
    final outside = daysOutsideInWindow(p);
    final blocksDone = p.blocks.where((b) => b.passes).length;
    final laterDate = result.status == EligibilityStatus.eligibleLater
        ? result.atEarliest
        : null;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Reveal(
        child: AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _CardHeader(icon: Icons.public_rounded, title: 'Physical presence', badge: p.passesTotal ? 'Requirement met' : 'In progress', done: p.passesTotal),
            const SizedBox(height: 14),
            _RequirementRow(
              title: 'Total days in New Zealand',
              value: '${_n(p.totalDays)} / ${_n(requiredTotalDays)}',
              fraction: p.totalDays / requiredTotalDays,
              done: p.passesTotal,
              caption:
                  'Whole days as a resident, ${formatShort(p.windowStartIso)} to ${formatShort(p.windowEndIso)}.',
            ),
            const SizedBox(height: 14),
            TileGrid(
              columns: 3,
              spacing: 10,
              children: [
                _StatTile(icon: Icons.flag_rounded, label: 'Required', value: _n(requiredTotalDays)),
                _StatTile(icon: Icons.flight_takeoff_rounded, label: 'Days outside NZ', value: _n(outside), tint: AppColors.muted),
                _StatTile(
                    icon: p.totalShortfall == 0 ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded,
                    label: 'Still needed',
                    value: p.totalShortfall == 0 ? 'None' : _n(p.totalShortfall),
                    color: _tone(p.totalShortfall == 0),
                    tint: _tone(p.totalShortfall == 0)),
              ],
            ),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      Reveal(
        index: 1,
        child: AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _CardHeader(icon: Icons.calendar_month_rounded, title: 'Annual presence', badge: '$blocksDone of ${p.blocks.length} met', done: blocksDone == p.blocks.length),
            const SizedBox(height: 4),
            const Text(
                'At least 240 days in each of the five 12-month periods, counted back from the application date.',
                style: AppText.small),
            const SizedBox(height: 16),
            for (var i = 0; i < p.blocks.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              _RequirementRow(
                title:
                    'Period ${p.blocks[i].index}${p.blocks[i].index == 1 ? ' (most recent)' : (p.blocks[i].index == 5 ? ' (oldest)' : '')}',
                subtitle:
                    '${formatShort(p.blocks[i].startIso)} to ${formatShort(p.blocks[i].endIso)}',
                value: '${p.blocks[i].daysPresent} / $requiredDaysPerBlock',
                fraction: p.blocks[i].daysPresent / requiredDaysPerBlock,
                done: p.blocks[i].passes,
                caption: p.blocks[i].passes
                    ? '${p.blocks[i].daysPresent - requiredDaysPerBlock} days to spare${p.blocks[i].daysAway > 0 ? ' · ${p.blocks[i].daysAway} outside NZ' : ''}'
                    : (p.blocks[i].residentDays < p.blocks[i].lengthDays
                        ? '${p.blocks[i].shortfall} more days needed. Only ${p.blocks[i].residentDays} of ${p.blocks[i].lengthDays} days fall after your residency start.'
                        : '${p.blocks[i].shortfall} more days needed.'),
              ),
            ],
          ]),
        ),
      ),
      if (laterDate != null) ...[
        const SizedBox(height: 14),
        Reveal(
          index: 2,
          child: Callout(
            title: 'On ${formatLong(laterDate.applicationIso)}',
            child: Text(
              'You would have ${_n(laterDate.totalDays)} days in NZ and meet all ${laterDate.blocks.length} annual periods.'
              '${result.limitedByOldestBlock ? ' Your date is set by the oldest period, which needs 240 days after your residency start (about 4 years and 8 months).' : ''}',
              style: AppText.small.copyWith(color: AppColors.body, height: 1.5),
            ),
          ),
        ),
      ],
    ]);
  }
}
