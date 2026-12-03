import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/motion.dart';
import 'nav_bar.dart';
import 'nav_compact.dart';

/// Bottom-tab shell. Android back on another tab returns to the Dashboard first, then exits.
///
/// The navigation bar adapts to scrolling: scrolling down in any tab's page makes it compact, scrolling up expands it
/// again (see [NavCompactController]); it never hides. Selecting a tab always restores the full-size bar.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _compact = NavCompactController();

  @override
  void dispose() {
    _compact.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.shell.currentIndex != widget.shell.currentIndex) _compact.reset();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && shell.currentIndex != 0) shell.goBranch(0);
      },
      child: Scaffold(
        // Pages run behind the floating bar, so there is no empty strip beside or under it.
        extendBody: true,
        body: NotificationListener<ScrollNotification>(
          onNotification: _compact.onScroll,
          child: _TabSettle(index: shell.currentIndex, child: shell),
        ),
        bottomNavigationBar: ListenableBuilder(
          listenable: _compact,
          builder: (context, _) => FloatingNavBar(
            index: shell.currentIndex,
            compact: _compact.compact,
            onSelected: (i) {
              if (i != shell.currentIndex) HapticFeedback.selectionClick();
              _compact.reset();
              shell.goBranch(i, initialLocation: i == shell.currentIndex);
            },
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
