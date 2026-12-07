import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/motion.dart';

/// Figures supplied by the business for the first setup screen. Not an official endorsement.
const trustProcessed = 100000;
const trustSince = 'Since 2023';
const trustRating = 4.9;

/// Where the fifth star is cut, as a share of its width. This leaves 80% of the
/// star's area filled; a cut at 80% of the width only trims one tip and still
/// reads as five full stars.
const trustLastStarFill = 0.686;

const trustCountDuration = Duration(milliseconds: 1400);
const _starEmpty = Color(0xFFD3DAE4);

/// Remembers, for this app session, that the figure has already counted up.
final _countedProvider = Provider<List<bool>>((ref) => [false]);

String _plus(int v) => '${v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}+';

/// Three equal boxes in one row: processed checks, since 2023, and the star rating.
class TrustBoxes extends StatelessWidget {
  const TrustBoxes({super.key});

  @override
  Widget build(BuildContext context) {
    final big = AppText.h2.copyWith(color: AppColors.brand, fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()]);
    final label = AppText.small.copyWith(fontSize: 12, fontWeight: FontWeight.w600);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: _Box(
            semantics: 'Processed ${_plus(trustProcessed)} eligibility checks',
            top: _CountUp(style: big),
            bottom: Text('Processed', style: label),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Box(
            semantics: trustSince,
            top: const Icon(Icons.event_available_rounded, size: 24, color: AppColors.brand),
            bottom: Text(trustSince, style: label.copyWith(color: AppColors.text, fontSize: 13)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Box(
            semantics: 'Rated $trustRating out of 5',
            // Four full stars and a visibly partial fifth.
            top: Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 5; i++) RatingStar(fill: i < 4 ? 1 : trustLastStarFill)]),
            bottom: Text('$trustRating/5', style: label.copyWith(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
        ),
      ]),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.semantics, required this.top, required this.bottom});
  final String semantics;
  final Widget top;
  final Widget bottom;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: semantics,
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadii.md), border: Border.all(color: AppColors.line)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(height: 28, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: top))),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, child: bottom),
            ]),
          ),
        ),
      );
}

/// Counts up to the figure once per session.
class _CountUp extends ConsumerStatefulWidget {
  const _CountUp({required this.style});
  final TextStyle style;

  @override
  ConsumerState<_CountUp> createState() => _CountUpState();
}

class _CountUpState extends ConsumerState<_CountUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: trustCountDuration);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final counted = ref.read(_countedProvider);
    if (counted.first || reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
    counted.first = true;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        // The hidden final figure reserves the space, so nothing moves while counting.
        Opacity(opacity: 0, child: Text(_plus(trustProcessed), style: widget.style)),
        RepaintBoundary(
          child: AnimatedBuilder(animation: _t, builder: (context, _) => Text(_plus((trustProcessed * _t.value).round()), style: widget.style)),
        ),
      ]);
}

/// One star, filled from the left up to [fill] of the star's own width. A painted
/// shape, not an icon: an icon's side margins would swallow most of a 10% gap.
class RatingStar extends StatelessWidget {
  const RatingStar({super.key, required this.fill});
  final double fill;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 0.5),
        child: CustomPaint(size: const Size.square(17), painter: _StarPainter(fill)),
      );
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.fill);
  final double fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final d = i.isEven ? r : r * 0.5;
      final x = r + d * math.cos(a), y = r + d * math.sin(a);
      i == 0 ? star.moveTo(x, y) : star.lineTo(x, y);
    }
    star.close();
    final bounds = star.getBounds();
    final split = bounds.left + bounds.width * fill;
    if (fill < 1) {
      // The empty part: grey, with an outline so its point stays clear on white.
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(split, bounds.top - 1, bounds.right + 1, bounds.bottom + 1));
      canvas.drawPath(star, Paint()..color = _starEmpty);
      canvas.drawPath(
        star,
        Paint()
          ..color = AppColors.faint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.restore();
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(bounds.left, bounds.top, split, bounds.bottom));
    canvas.drawPath(star, Paint()..color = AppColors.brand);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.fill != fill;
}
