import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'motion.dart';

/// Native-style confirmation dialog (Cupertino on iOS, Material on Android). Returns true if confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final r = await showAdaptiveDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(message),
      actions: [
        adaptiveAction(ctx, 'Cancel', false),
        adaptiveAction(ctx, confirmLabel, true, destructive: destructive),
      ],
    ),
  );
  return r ?? false;
}

Widget adaptiveAction(BuildContext ctx, String label, bool result,
    {bool destructive = false}) {
  final isIos = Theme.of(ctx).platform == TargetPlatform.iOS;
  if (isIos) {
    return TextButton(
      onPressed: () => Navigator.pop(ctx, result),
      child: Text(label,
          style: TextStyle(
              color: destructive ? AppColors.danger : null,
              fontWeight: result ? FontWeight.w700 : FontWeight.w400)),
    );
  }
  return TextButton(
    onPressed: () => Navigator.pop(ctx, result),
    child: Text(label.toUpperCase(),
        style: TextStyle(
            color: destructive ? AppColors.danger : AppColors.brand,
            fontWeight: FontWeight.w700)),
  );
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

/// One-shot lightweight confetti burst. Renders nothing when reduce-motion is on.
class Celebration extends StatefulWidget {
  const Celebration({super.key, this.count = 18, this.radius = 110});
  final int count;
  final double radius;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !reduceMotion(context)) {
      _started = true;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
              painter: _ConfettiPainter(_c.value, widget.count, widget.radius),
              size: Size.infinite),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.count, this.radius);
  final double t;
  final int count;
  final double radius;
  static const _colors = [
    Color(0xFF3B5BF6),
    Color(0xFF15803D),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
    Color(0xFF8B5CF6)
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < count; i++) {
      final angle = i / count * math.pi * 2 + (i % 2) * 0.2;
      final dist = radius * (0.6 + ((i * 37) % 40) / 100) * e;
      final pos = centre +
          Offset(math.cos(angle) * dist, math.sin(angle) * dist + 30 * t * t);
      final s = 7.0 + (i % 3) * 2;
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(t * 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.6),
            const Radius.circular(2)),
        Paint()
          ..color =
              _colors[i % _colors.length].withOpacity((1 - t).clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
