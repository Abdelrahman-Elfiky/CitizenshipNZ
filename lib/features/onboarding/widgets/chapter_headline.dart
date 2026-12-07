import 'package:flutter/material.dart';

import '../../../app/theme/app_typography.dart';

/// The upper part of the first-time date step: a large headline on navy, one word picked out in a blue to violet
/// gradient, over a very faint glow. It fills the height left over the wheel and shrinks as one piece on short screens.
class ChapterHeadline extends StatelessWidget {
  const ChapterHeadline({super.key});

  /// The least height the headline asks for; it grows into any spare space.
  static const minHeight = 112.0;

  static const headline = 'A new chapter begins here.';

  static const _accent = LinearGradient(colors: [Color(0xFF7C95FF), Color(0xFFC4A6FF)]);

  @override
  Widget build(BuildContext context) {
    final style = AppText.hero.copyWith(fontSize: 46, height: 1.02, letterSpacing: -1.6, color: Colors.white);
    return Semantics(
      container: true,
      header: true,
      label: headline,
      child: ExcludeSemantics(
        // The Stack's height comes from the spacer only, so the headline never forces the page to scroll.
        child: Stack(clipBehavior: Clip.none, children: [
          const SizedBox(width: double.infinity, height: minHeight),
          const Positioned.fill(child: CustomPaint(painter: _Glow())),
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('A new', style: style),
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: _accent.createShader,
                  // room under the baseline, so the gradient also covers the tail of the p
                  child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('chapter', style: style)),
                ),
                // takes back that room, so the three lines stay evenly spaced
                Transform.translate(offset: const Offset(0, -8), child: Text('begins here.', style: style)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A soft violet light behind the headline. Painted as a circle, so it has no edges to show.
class _Glow extends CustomPainter {
  const _Glow();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width * 0.78, size.height * 0.45);
    final radius = size.height * 0.6;
    canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0x2E7B5CF0), Color(0x007B5CF0)])
              .createShader(Rect.fromCircle(center: centre, radius: radius)));
  }

  @override
  bool shouldRepaint(_Glow old) => false;
}
