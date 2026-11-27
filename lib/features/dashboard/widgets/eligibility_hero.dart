import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/progress.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/dates.dart';
import '../services/eligibility.dart';

const _mint = Color(0xFF4ADE80);
const _periwinkle = Color(0xFF8FA2FF);
const _sky = Color(0xFF7DD3FC);
const _gold = Color(0xFFFBBF24);

/// Visual state of the countdown, derived only from the engine's result and progress.
enum _Stage { early, moderate, approaching, eligible, none }

_Stage _stageOf(EligibilityResult r, double progress) {
  if (r.status == EligibilityStatus.eligibleNow) return _Stage.eligible;
  if (r.status == EligibilityStatus.notFound) return _Stage.none;
  if (progress >= 0.75) return _Stage.approaching;
  if (progress >= 0.4) return _Stage.moderate;
  return _Stage.early;
}

extension on _Stage {
  /// Solid accent for the arc and highlights.
  Color get accent => switch (this) {
        _Stage.early => _periwinkle,
        _Stage.moderate => _sky,
        _Stage.approaching || _Stage.eligible => _mint,
        _Stage.none => _gold,
      };
  IconData get icon => switch (this) {
        _Stage.early => Icons.rocket_launch_outlined,
        _Stage.moderate => Icons.trending_up_rounded,
        _Stage.approaching => Icons.flag_outlined,
        _Stage.eligible => Icons.celebration_outlined,
        _Stage.none => Icons.info_outline_rounded,
      };
  String get badge => switch (this) {
        _Stage.early => 'Getting started',
        _Stage.moderate => 'Building momentum',
        _Stage.approaching => 'Almost there',
        _Stage.eligible => 'Eligible now',
        _Stage.none => 'Needs attention',
      };
}

/// The dashboard's one dark block: a flat navy card with a solid ring, the days left in large type, the earliest
/// date, a journey strip (residency, today, earliest) and a message that follows the user's real progress.
/// Every figure comes from the existing engine result.
class EligibilityHero extends StatelessWidget {
  const EligibilityHero({super.key, required this.result});
  final EligibilityResult result;

  @override
  Widget build(BuildContext context) {
    final progress = eligibilityProgress(result);
    final stage = _stageOf(result, progress);
    final eligible = stage == _Stage.eligible;
    final none = stage == _Stage.none;
    final days = result.daysUntilEarliest ?? 0;
    final width = MediaQuery.sizeOf(context).width;
    final size = math.min(220.0, width - 110);
    final percent = (progress * 100).floor();

    return Container(
      decoration: BoxDecoration(color: AppColors.nav, borderRadius: BorderRadius.circular(28)),
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xl, AppSpace.lg, AppSpace.lg),
      child: Column(children: [
        _StatusPill(stage: stage),
        const SizedBox(height: AppSpace.lg),
        Stack(alignment: Alignment.center, children: [
          ProgressRing(
            value: progress,
            size: size,
            stroke: 10,
            color: stage.accent,
            trackColor: AppColors.darkTrack,
            semanticLabel: none ? 'No eligibility date found' : (eligible ? 'Eligible now. 100 percent.' : '$days days left. $percent percent of the way to your earliest date.'),
            center: Column(mainAxisSize: MainAxisSize.min, children: [
              if (none)
                Icon(Icons.help_outline_rounded, size: size * 0.26, color: stage.accent)
              else if (eligible)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduceMotion(context) ? 1 : 0.6, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                  child: Icon(Icons.check_circle_rounded, size: size * 0.26, color: _mint),
                )
              else
                CountUp(
                  value: days,
                  style: AppText.hero.copyWith(color: Colors.white, fontSize: size * 0.27, height: 1.0, letterSpacing: -2, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              const SizedBox(height: 6),
              Text(none ? 'NO DATE FOUND' : (eligible ? 'ELIGIBLE NOW' : 'DAYS LEFT'), style: AppText.label.copyWith(color: AppColors.onDarkMuted, letterSpacing: 1.6, fontSize: 12)),
            ]),
          ),
          if (eligible) const Positioned.fill(child: Celebration(count: 20, radius: 150)),
        ]),
        const SizedBox(height: AppSpace.xl),
        Text('EARLIEST POTENTIAL ELIGIBILITY', style: AppText.label.copyWith(color: AppColors.onDarkMuted)),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(result.earliestIso == null ? 'Not found' : formatLong(result.earliestIso!), textAlign: TextAlign.center, style: AppText.h1.copyWith(fontSize: 26, color: Colors.white)),
        ),
        if (!none) ...[
          const SizedBox(height: AppSpace.lg),
          _JourneyStrip(result: result, progress: progress, accent: stage.accent),
        ],
        const SizedBox(height: AppSpace.lg),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(stage.icon, size: 16, color: stage.accent),
          const SizedBox(width: 8),
          Expanded(child: Text(motivationalMessage(result, progress), style: AppText.small.copyWith(color: AppColors.onDarkMuted, height: 1.45))),
        ]),
      ]),
    );
  }
}

/// Residency date, today and the earliest date on one line. Purely presentational: it only reads the engine result.
class _JourneyStrip extends StatelessWidget {
  const _JourneyStrip({required this.result, required this.progress, required this.accent});
  final EligibilityResult result;
  final double progress;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final end = result.earliestIso;
    if (end == null) return const SizedBox.shrink();
    final p = progress.clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: Column(children: [
        SizedBox(
          height: 34,
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            final x = (w - 14) * p;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: 23, child: Container(height: 2, color: AppColors.darkTrack)),
              Positioned(left: 0, top: 23, child: Container(height: 2, width: x + 7, color: accent)),
              Positioned(left: 0, top: 19, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: accent, shape: BoxShape.circle))),
              Positioned(right: 0, top: 19, child: Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.navInactive, width: 1.5)))),
              if (p > 0 && p < 1) ...[
                Positioned(left: (x - 12).clamp(0.0, math.max(0.0, w - 40)), top: 0, child: Text('Today', style: AppText.label.copyWith(color: Colors.white, fontSize: 10.5))),
                Positioned(left: x, top: 17, child: Container(width: 14, height: 14, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.nav, width: 2)))),
              ],
            ]);
          }),
        ),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _EndLabel(title: 'Resident', date: formatShort(result.visaIso), align: CrossAxisAlignment.start))),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: _EndLabel(title: 'Eligible', date: formatShort(end), align: CrossAxisAlignment.end))),
        ]),
      ]),
    );
  }
}

class _EndLabel extends StatelessWidget {
  const _EndLabel({required this.title, required this.date, required this.align});
  final String title;
  final String date;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: align, children: [
        Text(title.toUpperCase(), style: AppText.label.copyWith(color: AppColors.navInactive, fontSize: 10.5)),
        Text(date, style: AppText.bodyStrong.copyWith(color: Colors.white, fontSize: 13.5)),
      ]);
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.stage});
  final _Stage stage;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
        decoration: BoxDecoration(color: stage.accent.withOpacity(0.14), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(stage.icon, size: 16, color: stage.accent),
          const SizedBox(width: 6),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(stage.badge, maxLines: 1, style: AppText.bodyStrong.copyWith(fontSize: 13, color: stage.accent)))),
        ]),
      );
}
