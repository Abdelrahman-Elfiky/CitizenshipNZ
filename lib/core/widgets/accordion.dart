import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import 'motion.dart';

/// Expandable card: the body animates its height (AnimatedSize) and the chevron rotates.
class Accordion extends StatefulWidget {
  const Accordion(
      {super.key,
      required this.title,
      required this.child,
      this.initiallyOpen = false,
      this.leading,
      this.caption});
  final String title;
  final Widget child;
  final bool initiallyOpen;
  final Widget? leading;
  final String? caption;

  @override
  State<Accordion> createState() => _AccordionState();
}

class _AccordionState extends State<Accordion> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final dur = reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          container: true,
          button: true,
          expanded: _open,
          label: widget.title,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Row(children: [
                if (widget.leading != null) ...[
                  widget.leading!,
                  const SizedBox(width: 12)
                ],
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.title, style: AppText.title),
                        if (widget.caption != null)
                          Text(widget.caption!, style: AppText.small),
                      ]),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: dur,
                  child: const Icon(Icons.keyboard_arrow_down_rounded,
                      color: AppColors.muted),
                ),
              ]),
            ),
          ),
        ),
        AnimatedSize(
          duration: dur,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                  child: widget.child)
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}
