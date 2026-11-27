import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import 'motion.dart';

/// Horizontal progress bar whose fill animates to the new value.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar(
      {super.key,
      required this.value,
      this.color = AppColors.brand,
      this.height = 8,
      this.semanticLabel});
  final double value;
  final Color color;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final dur = reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 650);
    return Semantics(
      label: semanticLabel,
      value: '${(v * 100).round()}%',
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: height,
            color: AppColors.line,
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: v),
              duration: dur,
              curve: Curves.easeOutCubic,
              builder: (_, t, __) => FractionallySizedBox(
                widthFactor: t,
                child: Container(
                    decoration: BoxDecoration(
                        color: color, borderRadius: BorderRadius.circular(99))),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular progress with centred text; the arc animates.
class ProgressRing extends StatelessWidget {
  const ProgressRing(
      {super.key,
      required this.value,
      this.size = 110,
      this.stroke = 10,
      this.color = AppColors.brand,
      this.gradient,
      this.trackColor = AppColors.line,
      this.label,
      this.sublabel,
      this.center,
      this.semanticLabel});
  final double value;
  final double size;
  final double stroke;
  final Color color;

  /// Optional arc colours (start to end of the sweep); defaults to a light variant of [color].
  final List<Color>? gradient;
  final Color trackColor;
  final String? label;
  final String? sublabel;

  /// Custom content for the middle of the ring (replaces label/sublabel).
  final Widget? center;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final dur = reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 900);
    return Semantics(
      label:
          semanticLabel ?? (label == null ? null : '$label ${sublabel ?? ''}'),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          // the animating arc repaints every frame; keep that out of the surrounding card
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: v),
              duration: dur,
              curve: Curves.easeOutCubic,
              builder: (_, t, __) => CustomPaint(
                  size: Size.square(size),
                  painter: _RingPainter(t, color, stroke, gradient, trackColor)),
            ),
          ),
          ExcludeSemantics(
            child: center ??
                Column(mainAxisSize: MainAxisSize.min, children: [
                  if (label != null) Text(label!, style: AppText.h2),
                  if (sublabel != null)
                    Text(sublabel!,
                        style: AppText.small.copyWith(fontSize: 11.5)),
                ]),
          ),
        ]),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color, this.stroke, this.gradient, this.trackColor);
  final double t;
  final Color color;
  final double stroke;
  final List<Color>? gradient;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    final sweep = math.pi * 2 * t;
    // flat, solid arc: no glow, no gradient (the [gradient] argument is accepted for compatibility and ignored)
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (t > 0) canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.color != color || old.trackColor != trackColor || old.gradient != gradient;
}
