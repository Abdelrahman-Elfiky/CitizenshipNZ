import 'package:flutter/material.dart';

bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Shared motion tokens so every screen moves the same way.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const enter = Curves.easeOutCubic;
  static const emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
}

/// Fade + slide-up on first build, optionally staggered. The delay lives inside one controller (no timers),
/// so it is cheap and disposal-safe. Skipped when reduce-motion is on.
class Reveal extends StatefulWidget {
  const Reveal(
      {super.key,
      required this.child,
      this.index = 0,
      this.dx = 0,
      this.dy = 16});
  final Widget child;
  final int index;
  final double dx;
  final double dy;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _run = 420;
  late final int _delay = 60 * widget.index.clamp(0, 8);
  late final AnimationController _c = AnimationController(
      vsync: this, duration: Duration(milliseconds: _run + _delay));
  late final Animation<double> _a = CurvedAnimation(
      parent: _c,
      curve: Interval(_delay / (_run + _delay), 1, curve: AppMotion.emphasized));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        // The content is static while it fades in: give it its own layer so only opacity/offset change per frame.
        child: RepaintBoundary(child: widget.child),
        builder: (context, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(
              offset: Offset(
                  widget.dx * (1 - _a.value), widget.dy * (1 - _a.value)),
              child: child),
        ),
      );
}

/// Counts a whole number up to [value] on first build (and when it changes). Static under reduce-motion.
class CountUp extends StatelessWidget {
  const CountUp(
      {super.key, required this.value, this.style, this.suffix = ''});
  final int value;
  final TextStyle? style;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return Text('$value$suffix', style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text('${v.round()}$suffix', style: style),
    );
  }
}

/// Scale-down feedback while pressed, with a tap callback. Cheap: one implicit animation.
class PressScale extends StatefulWidget {
  const PressScale(
      {super.key,
      required this.child,
      this.onTap,
      this.scale = 0.97,
      this.semanticLabel,
      this.enabled = true});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final String? semanticLabel;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && widget.enabled && widget.onTap != null) {
      setState(() => _down = v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    return Semantics(
      container: true,
      button: true,
      enabled: widget.enabled && widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: _down && !reduce ? widget.scale : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: _down ? 0.88 : 1,
            duration: const Duration(milliseconds: 110),
            child: ExcludeSemantics(child: widget.child),
          ),
        ),
      ),
    );
  }
}
