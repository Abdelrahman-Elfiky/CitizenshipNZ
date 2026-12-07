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
    this.framed = false,
    this.above,
    this.roomyRows = true,
  });

  /// Fills the space over the wheel (framed layout only).
  final Widget? above;

  /// Taller wheel rows on tall screens (framed layout only).
  final bool roomyRows;

  /// First-time setup: [above] sits on navy that runs down behind the top of the wheel's raised frame.
  final bool framed;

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

  Widget _framedBody(Widget selector, List<Widget> notes) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: ColoredBox(
            color: AppColors.nav,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xs, AppSpace.xl, AppSpace.md),
              child: above,
            ),
          ),
        ),
        CustomPaint(
          painter: const _Cradle(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadii.lg + 8),
                boxShadow: const [BoxShadow(color: Color(0x290B1B33), blurRadius: 28, offset: Offset(0, 12))],
              ),
              child: selector,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.sm),
          child: Column(children: notes),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final chosen = value.isNotEmpty && isValidIsoDate(value);
    final short = MediaQuery.sizeOf(context).height < 700; // fewer wheel rows on small screens
    final top = safeTop ? MediaQuery.paddingOf(context).top : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final tall = framed && roomyRows && MediaQuery.sizeOf(context).height >= 780;
    final selector = Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: WheelDateSelector(
        value: chosen ? isoToLocalDate(value) : null,
        initial: initial,
        min: min,
        max: max,
        compact: short,
        itemExtent: tall ? 52 : 44,
        onChanged: (d) => onChanged(dateToIso(d)),
      ),
    );
    final notes = [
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
    ];
    return DecoratedBox(
      // navy behind the upper part when framed, so no light hairline shows where the stage meets the dark header
      decoration: BoxDecoration(
        color: framed ? null : AppColors.pageBg,
        gradient: framed
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.nav, AppColors.nav, AppColors.pageBg, AppColors.pageBg],
                stops: [0, 0.2, 0.2, 1])
            : null,
      ),
      child: Column(children: [
        if (leading != null) Padding(padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, 0), child: leading),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: framed
                    // the panel takes the spare height, so the column's height has to be worked out first
                    ? IntrinsicHeight(child: _framedBody(selector, notes))
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [selector, const SizedBox(height: AppSpace.lg), ...notes]),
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

/// Carries the navy of the panel down behind the upper part of the wheel's frame, joining the two.
class _Cradle extends CustomPainter {
  const _Cradle();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(0, -1, size.width, size.height * 0.4, bottomLeft: const Radius.circular(36), bottomRight: const Radius.circular(36)),
      Paint()..color = AppColors.nav,
    );
  }

  @override
  bool shouldRepaint(_Cradle old) => false;
}
