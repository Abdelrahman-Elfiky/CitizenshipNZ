import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import '../../features/calculator/services/dates.dart';
import 'wheel_date_picker.dart';

/// A full-screen date step in which the scroll wheel is the only date element: nothing is shown above it. The
/// explanation and any error sit underneath, and [actions] at the bottom. [title] names the control for screen readers.
/// Set [safeTop] when the stage is the whole screen (adds the status-bar inset).
class ImmersiveDateStage extends StatelessWidget {
  const ImmersiveDateStage({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.initial,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.actions,
    this.hint,
    this.error,
    this.leading,
    this.safeTop = false,
  });

  final String title;
  final String description;
  final String value;
  final DateTime initial;
  final DateTime min;
  final DateTime max;
  final ValueChanged<String> onChanged;
  final List<Widget> actions;
  final String? hint;
  final String? error;
  final Widget? leading;
  final bool safeTop;

  @override
  Widget build(BuildContext context) {
    final chosen = value.isNotEmpty && isValidIsoDate(value);
    final short = MediaQuery.sizeOf(context).height < 700; // fewer wheel rows on small screens
    final top = safeTop ? MediaQuery.paddingOf(context).top : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: AppColors.pageBg,
      child: Column(children: [
        if (leading != null) Padding(padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, 0), child: leading),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Semantics(
                      container: true,
                      explicitChildNodes: true,
                      label: title,
                      child: WheelDateSelector(
                        value: chosen ? isoToLocalDate(value) : null,
                        initial: initial,
                        min: min,
                        max: max,
                        compact: short,
                        onChanged: (d) => onChanged(dateToIso(d)),
                      ),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    if (error != null) ...[
                      Semantics(
                        liveRegion: true,
                        child: Row(children: [
                          const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.danger),
                          const SizedBox(width: 8),
                          Expanded(child: Text(error!, style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600))),
                        ]),
                      ),
                      const SizedBox(height: AppSpace.sm),
                    ],
                    Text(description, textAlign: TextAlign.center, style: AppText.small.copyWith(height: 1.45)),
                    if (hint != null) ...[
                      const SizedBox(height: AppSpace.sm),
                      Text(hint!, textAlign: TextAlign.center, style: AppText.small),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
        Container(
          color: AppColors.pageBg,
          padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.lg + bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ]),
    );
  }
}
