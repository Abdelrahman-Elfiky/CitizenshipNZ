import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/motion.dart';
import 'theme/app_colors.dart';
import 'theme/app_typography.dart';

/// Bottom-tab shell. Android back on another tab returns to the Dashboard first, then exits.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  /// Journey-themed set: progress ring, flight, route, compass, you.
  static const _items = [
    (Icons.donut_large_outlined, Icons.donut_large_rounded, 'Dashboard'),
    (Icons.flight_takeoff_outlined, Icons.flight_takeoff_rounded, 'History'),
    (Icons.route_outlined, Icons.route_rounded, 'Planner'),
    (Icons.explore_outlined, Icons.explore_rounded, 'Guides'),
    (Icons.account_circle_outlined, Icons.account_circle_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && shell.currentIndex != 0) shell.goBranch(0);
      },
      child: Scaffold(
        body: _TabSettle(index: shell.currentIndex, child: shell),
        bottomNavigationBar: _FloatingNavBar(
          index: shell.currentIndex,
          onSelected: (i) {
            if (i != shell.currentIndex) HapticFeedback.selectionClick();
            shell.goBranch(i, initialLocation: i == shell.currentIndex);
          },
        ),
      ),
    );
  }
}

/// A flat navy bar that floats above the page. One brand-coloured capsule slides between destinations behind the
/// selected icon; unselected icons stay quiet outlines.
class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.index, required this.onSelected});
  final int index;
  final ValueChanged<int> onSelected;

  static const _capW = 54.0, _capH = 32.0, _barH = 70.0, _top = 10.0;

  @override
  Widget build(BuildContext context) {
    final dur = reduceMotion(context) ? Duration.zero : AppMotion.base;
    return ColoredBox(
      color: AppColors.pageBg,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Container(
            height: _barH,
            decoration: BoxDecoration(
              color: AppColors.nav,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.darkTrack),
              boxShadow: const [BoxShadow(color: Color(0x520B1B33), blurRadius: 26, offset: Offset(0, 10))],
            ),
            child: LayoutBuilder(builder: (context, c) {
              final tabW = c.maxWidth / AppShell._items.length;
              return Stack(children: [
                AnimatedPositioned(
                  duration: dur,
                  curve: AppMotion.emphasized,
                  left: index * tabW + (tabW - _capW) / 2,
                  top: _top,
                  width: _capW,
                  height: _capH,
                  child: const DecoratedBox(decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.all(Radius.circular(16)))),
                ),
                Row(children: [
                  for (var i = 0; i < AppShell._items.length; i++)
                    Expanded(
                      child: _NavItem(
                        icon: AppShell._items[i].$1,
                        selectedIcon: AppShell._items[i].$2,
                        label: AppShell._items[i].$3,
                        selected: i == index,
                        position: i + 1,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ]),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.position, required this.onTap});
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final int position;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dur = reduceMotion(context) ? Duration.zero : AppMotion.base;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '$label, tab $position of 5',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: _FloatingNavBar._top),
            child: Column(mainAxisAlignment: MainAxisAlignment.start, children: [
              SizedBox(
                height: _FloatingNavBar._capH,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: dur,
                    transitionBuilder: (child, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(a), child: child)),
                    child: Icon(selected ? selectedIcon : icon, key: ValueKey(selected), size: 22, color: selected ? Colors.white : AppColors.navInactive),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: dur,
                style: AppText.label.copyWith(fontSize: 11, letterSpacing: 0.1, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? Colors.white : AppColors.navInactive),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Crossfade-style settle when the selected tab changes: the content fades up and moves 8 px into place. The child
/// instance never changes, so every branch keeps its state.
class _TabSettle extends StatefulWidget {
  const _TabSettle({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_TabSettle> createState() => _TabSettleState();
}

class _TabSettleState extends State<_TabSettle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);

  @override
  void didUpdateWidget(_TabSettle old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !reduceMotion(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final t = Curves.easeOutCubic.transform(_c.value);
        return Opacity(opacity: 0.55 + 0.45 * t, child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child));
      },
    );
  }
}
