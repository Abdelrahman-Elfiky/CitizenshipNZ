import 'package:flutter/material.dart';

import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/motion.dart';

/// Guides already revealed since the app started, so scrolling away and back, or reopening, does not replay it.
@visibleForTesting
final revealedGuides = <String>{};

/// The title and opening paragraph of a guide, revealed progressively the first time the guide is opened.
///
/// The whole text is laid out from the start (the part not yet revealed is transparent), so nothing reflows or jumps,
/// and screen readers get the full text at once. A tap finishes it immediately; reduce-motion skips it.
class GuideIntro extends StatefulWidget {
  const GuideIntro({super.key, required this.id, required this.heading, this.opening});
  final String id;
  final String heading;
  final Block? opening;

  @override
  State<GuideIntro> createState() => _GuideIntroState();
}

class _GuideIntroState extends State<GuideIntro> with SingleTickerProviderStateMixin {
  late final int _headingLength = widget.heading.length;
  late final int _total = _headingLength + (widget.opening?.segs.fold<int>(0, (n, s) => n + s.text.length) ?? 0);

  /// About 4 ms a character, kept between half a second and 1.4 seconds.
  late final AnimationController _c = AnimationController(
      vsync: this, duration: Duration(milliseconds: (_total * 4).clamp(500, 1400)));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!revealedGuides.add(widget.id) || reduceMotion(context)) {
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
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => _c.value = 1,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final shown = (_total * _c.value).round();
            final h = shown.clamp(0, _headingLength);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                header: true,
                label: widget.heading,
                child: ExcludeSemantics(
                  child: Text.rich(TextSpan(style: AppText.h1, children: [
                    TextSpan(text: widget.heading.substring(0, h)),
                    if (h < _headingLength)
                      TextSpan(text: widget.heading.substring(h), style: const TextStyle(color: Colors.transparent)),
                  ])),
                ),
              ),
              if (widget.opening != null) ...[
                const SizedBox(height: 16),
                RichSegs(widget.opening!.segs, visibleChars: _c.isCompleted ? null : (shown - h)),
              ],
            ]);
          },
        ),
      );
}
