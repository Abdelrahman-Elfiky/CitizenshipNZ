import 'package:flutter/material.dart';

import '../../../app/theme/app_typography.dart';

/// The upper part of the first-time date step: a small, softly lit scene of a New Zealand dawn (sun coming up behind a
/// mountain, a kiwi setting out along a path) over a short headline. The sun rises once when the step opens. It fills the
/// height left over the wheel and is scaled as one piece.
class JourneyPanel extends StatelessWidget {
  const JourneyPanel({super.key});

  /// The least height the panel asks for; it grows into any spare space.
  static const minHeight = 112.0;

  static const headline = 'A new chapter begins here.';

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      container: true,
      header: true,
      label: headline,
      child: ExcludeSemantics(
        // The Stack's height comes from the spacer only, so the artwork never forces the page to scroll.
        child: Stack(children: [
          const SizedBox(width: double.infinity, height: minHeight),
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.contain,
              child: MediaQuery.withNoTextScaling(
                child: SizedBox(
                  width: 300,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: still ? 1 : 0, end: 1),
                      duration: still ? Duration.zero : const Duration(milliseconds: 1200),
                      curve: Curves.easeOutCubic,
                      builder: (context, rise, _) =>
                          RepaintBoundary(child: CustomPaint(size: const Size(292, 176), painter: _Morning(rise))),
                    ),
                    const SizedBox(height: 14),
                    Text(headline,
                        maxLines: 1,
                        style: AppText.small.copyWith(
                            fontSize: 20, height: 1.2, letterSpacing: -0.3, color: Colors.white, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Morning extends CustomPainter {
  const _Morning(this.rise);

  /// 0 to 1: how far the sun has come up.
  final double rise;

  Paint _fade(List<Color> colors, Rect area, [List<double>? stops]) => Paint()
    ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops)
        .createShader(area);

  Paint _glow(Offset centre, double radius, Color color) => Paint()
    ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: centre, radius: radius));

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final area = Offset.zero & size;
    final frame = RRect.fromRectAndRadius(area, const Radius.circular(32));
    canvas.drawRRect(
        frame.shift(const Offset(0, 10)),
        Paint()
          ..color = const Color(0x52000614)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16));
    canvas.save();
    canvas.clipRRect(frame);

    // dawn sky, night blue overhead to apricot on the horizon
    canvas.drawRect(
        area,
        _fade(const [Color(0xFF172A66), Color(0xFF3B4FC4), Color(0xFF9C86D9), Color(0xFFFFB99A)], area, const [0, 0.34, 0.56, 0.74]));
    for (final (x, y, r) in const [(34.0, 26.0, 0.9), (70.0, 15.0, 0.6), (152.0, 21.0, 0.7), (262.0, 23.0, 0.6)]) {
      canvas.drawCircle(Offset(x, y), r, Paint()..color = const Color(0xB3FFFFFF));
    }

    final sun = Offset(w * 0.70, 108 - 36 * rise);
    canvas.drawCircle(sun, 76, _glow(sun, 76, const Color(0x99FFD2A8)));
    canvas.drawCircle(sun, 19, _fade(const [Color(0xFFFFF6E6), Color(0xFFFFCF9C)], Rect.fromCircle(center: sun, radius: 19)));

    // far ridge, hazy with distance
    canvas.drawPath(
        Path()
          ..moveTo(0, 112)
          ..cubicTo(30, 92, 52, 112, 82, 104)
          ..cubicTo(150, 82, 196, 116, 232, 98)
          ..cubicTo(256, 88, 276, 98, w, 94)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        _fade(const [Color(0xFF8F86CE), Color(0xFFC59DC4)], Rect.fromLTRB(0, 88, w, 132)));

    // a snow-capped cone, as Taranaki stands over its plain: lit on the side facing the sun
    const peak = Offset(106, 48);
    final mountain = Path()
      ..moveTo(18, 130)
      ..cubicTo(62, 110, 82, 78, 99, 51)
      ..quadraticBezierTo(peak.dx, 45, 113, 51)
      ..cubicTo(132, 80, 156, 112, 204, 130)
      ..close();
    canvas.drawPath(mountain, _fade(const [Color(0xFF4A55A8), Color(0xFF6D69B4)], const Rect.fromLTRB(18, 46, 204, 130)));
    canvas.save();
    canvas.clipPath(mountain);
    canvas.drawPath(
        Path()
          ..moveTo(peak.dx, 40)
          ..lineTo(220, 40)
          ..lineTo(220, 132)
          ..lineTo(134, 132)
          ..quadraticBezierTo(124, 84, peak.dx, 40)
          ..close(),
        Paint()..color = const Color(0x2EFFB4A2));
    canvas.drawPath(
        Path()
          ..moveTo(80, 40)
          ..lineTo(134, 40)
          ..lineTo(128, 78)
          ..quadraticBezierTo(120, 70, 116, 66)
          ..lineTo(112, 79)
          ..lineTo(105, 64)
          ..lineTo(98, 76)
          ..lineTo(95, 66)
          ..quadraticBezierTo(90, 72, 82, 77)
          ..close(),
        _fade(const [Color(0xFFFFFFFF), Color(0xFFDCD9F7)], const Rect.fromLTRB(80, 48, 134, 80)));
    canvas.restore();

    // low mist between the mountain and the land
    canvas.drawRect(
        Rect.fromLTRB(0, 98, w, 132),
        _fade(const [Color(0x00FFD9CB), Color(0x80FFD9CB), Color(0x00FFD9CB)], Rect.fromLTRB(0, 98, w, 132)));

    canvas.drawPath(
        Path()
          ..moveTo(0, 122)
          ..cubicTo(54, 106, 112, 138, 176, 122)
          ..cubicTo(222, 110, 256, 114, w, 120)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        _fade(const [Color(0xFF3C7C93), Color(0xFF1F4966)], Rect.fromLTRB(0, 112, w, h)));
    final front = Path()
      ..moveTo(0, 144)
      ..cubicTo(60, 128, 132, 150, 204, 146)
      ..cubicTo(240, 144, 268, 136, w, 134)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, _fade(const [Color(0xFF1E5260), Color(0xFF0E2A40)], Rect.fromLTRB(0, 134, w, h)));

    // a ribbon of light: the way ahead, narrowing into the distance
    canvas.drawPath(
        Path()
          ..moveTo(140, h)
          ..cubicTo(166, 158, 224, 156, 214, 142)
          ..cubicTo(208, 134, 202, 130, 208, 124)
          ..cubicTo(207, 130, 218, 133, 228, 142)
          ..cubicTo(242, 156, 198, 162, 188, h)
          ..close(),
        _fade(const [Color(0xFFFFE3C8), Color(0x59FFD9B8)], Rect.fromLTRB(0, 124, w, h)));

    _kiwi(canvas);
    canvas.restore();
    canvas.drawRRect(
        frame.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x59FFFFFF), Color(0x0DFFFFFF)],
          ).createShader(area));
  }

  /// A kiwi in profile facing the sunrise, edged by its light.
  void _kiwi(Canvas canvas) {
    canvas.save();
    canvas.translate(53.5, 97.3);
    canvas.scale(0.42);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(94, 156), width: 124, height: 14),
        Paint()
          ..color = const Color(0x80020B18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    const ink = Color(0xFF0A1730);
    final legs = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    canvas.drawPath(
        Path()
          ..moveTo(76, 128)
          ..lineTo(67, 153)
          ..lineTo(82, 154)
          ..moveTo(102, 128)
          ..lineTo(111, 153)
          ..lineTo(126, 154),
        legs);
    final body = Path()
      ..moveTo(169, 54)
      ..cubicTo(166, 34, 140, 28, 126, 44)
      ..cubicTo(90, 28, 32, 46, 30, 92)
      ..cubicTo(28, 132, 80, 146, 118, 130)
      ..cubicTo(142, 120, 154, 102, 160, 80)
      ..cubicTo(176, 78, 202, 98, 220, 134)
      ..cubicTo(212, 96, 194, 64, 169, 54)
      ..close();
    canvas.drawPath(body, _fade(const [Color(0xFF243A66), ink], const Rect.fromLTRB(30, 34, 220, 140), const [0, 0.7]));
    canvas.save();
    canvas.clipPath(body);
    canvas.drawPath(
        Path.combine(PathOperation.difference, body, body.shift(const Offset(-2, 2.6))),
        Paint()..color = const Color(0x99FFC7A3));
    canvas.restore();
    canvas.drawCircle(const Offset(151, 52), 3.6, Paint()..color = const Color(0xFFFFF3E2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Morning old) => old.rise != rise;
}
