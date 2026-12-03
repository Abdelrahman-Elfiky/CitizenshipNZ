import 'package:flutter/material.dart';

import '../core/widgets/motion.dart';
import 'theme/app_colors.dart';

/// The five destinations (journey-themed set: progress ring, flight, route, compass, you).
const navItems = [
  (Icons.donut_large_outlined, Icons.donut_large_rounded, 'Dashboard'),
  (Icons.flight_takeoff_outlined, Icons.flight_takeoff_rounded, 'History'),
  (Icons.route_outlined, Icons.route_rounded, 'Planner'),
  (Icons.explore_outlined, Icons.explore_rounded, 'Guides'),
  (Icons.account_circle_outlined, Icons.account_circle_rounded, 'Profile'),
];

/// Adaptive navigation.
///
/// Expanded (normal): a clean, flat white bar with a hairline border, inset from the screen edges, with five evenly
/// spaced line icons. The active destination is a filled navy icon with a small brand dot under it; the rest are quiet
/// outlines. No labels, capsules, shadows or extra chrome (every destination keeps its spoken label for screen readers).
///
/// Compact ([compact] true, used while scrolling down): a floating navy pill, centred, icon-only, with a short brand
/// underline under the active icon. The compact design and the expand/collapse animation are driven by the same
/// [t] value as before: every property below interpolates from the expanded value (t = 0) to the compact value (t = 1).
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.index, required this.onSelected, this.compact = false});
  final int index;
  final ValueChanged<int> onSelected;
  final bool compact;

  static const _barExpanded = 56.0;
  static const _barCompact = 44.0;
  static const _pillWidth = 248.0;
  static const _sidePad = 16.0;
  static const _bottomPad = 8.0;
  static const _maxWidth = 440.0;

  static double _l(double a, double b, double t) => a + (b - a) * t;

  /// Height of the bar itself for a given compact amount [t] in 0..1. Exposed for tests.
  @visibleForTesting
  static double heightFor(double t) => _l(_barExpanded, _barCompact, t);

  /// Bar height plus its outer vertical margins. The same in both states, so pages never jump while the bar changes.
  /// Exposed for tests.
  @visibleForTesting
  static double outerHeightFor(double t) => heightFor(t) + _l(0, _barExpanded - _barCompact, t) + _bottomPad;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    final dur = reduce ? Duration.zero : AppMotion.base;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: index.toDouble()),
      duration: dur,
      curve: AppMotion.emphasized,
      builder: (context, pos, _) => TweenAnimationBuilder<double>(
        tween: Tween<double>(end: compact ? 1 : 0),
        duration: dur,
        curve: Curves.easeOutCubic,
        builder: (context, t, _) {
          final barH = _l(_barExpanded, _barCompact, t);
          // nothing is painted around the bar: the page shows through on every side
          return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(_sidePad, _l(0, _barExpanded - _barCompact, t), _sidePad, _bottomPad),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: SizedBox(
                  width: double.infinity,
                  height: barH,
                  child: LayoutBuilder(builder: (context, c) {
                    final barW = _l(c.maxWidth, _pillWidth, t);
                    final left = (c.maxWidth - barW) / 2;
                    final tabW = barW / navItems.length;
                    final cx = left + pos * tabW + tabW / 2;
                    final dotW = _l(5, 14, t);
                    final dotH = _l(5, 3, t);
                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned(
                        left: left,
                        width: barW,
                        top: 0,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color.lerp(AppColors.surface, AppColors.nav, t),
                            borderRadius: BorderRadius.circular(22),
                            // uniform border (required with rounded corners): hairline-grey when flat, dark track when compact
                            border: Border.all(color: Color.lerp(AppColors.line, AppColors.darkTrack, t)!),
                            boxShadow: [BoxShadow(color: Color.fromRGBO(0x0B, 0x1B, 0x33, 0.3216 * t), blurRadius: 26, offset: const Offset(0, 10))],
                          ),
                        ),
                      ),
                      // active indicator: a small dot when expanded, the short underline when compact
                      Positioned(
                        left: cx - dotW / 2,
                        width: dotW,
                        bottom: 7,
                        height: dotH,
                        child: DecoratedBox(decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(dotH / 2))),
                      ),
                      for (var i = 0; i < navItems.length; i++)
                        Positioned(
                          left: left + i * tabW,
                          width: tabW,
                          top: 0,
                          bottom: 0,
                          child: _Tab(
                            icon: navItems[i].$1,
                            selectedIcon: navItems[i].$2,
                            label: navItems[i].$3,
                            selected: i == index,
                            position: i + 1,
                            t: t,
                            onTap: () => onSelected(i),
                          ),
                        ),
                    ]);
                  }),
                    ),
                  ),
                ),
              ),
            );
        },
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.position, required this.t, required this.onTap});
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final int position;
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = FloatingNavBar._l(26, 22, t);
    final top = FloatingNavBar._l(12, 11, t);
    final activeColor = Color.lerp(AppColors.nav, Colors.white, t)!;
    final idleColor = Color.lerp(AppColors.muted, AppColors.navInactive, t)!;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '$label, tab $position of 5',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              top: top,
              left: 0,
              right: 0,
              child: Center(child: Icon(selected ? selectedIcon : icon, size: size, color: selected ? activeColor : idleColor)),
            ),
          ]),
        ),
      ),
    );
  }
}
