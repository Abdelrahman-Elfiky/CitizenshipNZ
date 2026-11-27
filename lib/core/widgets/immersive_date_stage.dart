import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import '../../features/calculator/services/dates.dart';
import 'wheel_date_picker.dart';

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _periwinkle = Color(0xFF8FA2FF);

/// A full-screen date step, split in two: a navy header with the title, description and a large live preview of the
/// chosen date, and a light panel with the number wheels. Everything is visible immediately: there is no field to tap
/// first. [actions] sit at the bottom. Set [safeTop] when the stage is the whole screen (adds the status-bar inset).
class ImmersiveDateStage extends StatefulWidget {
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
  State<ImmersiveDateStage> createState() => _ImmersiveDateStageState();
}

class _ImmersiveDateStageState extends State<ImmersiveDateStage> {
  late DateTime _preview = widget.value.isNotEmpty && isValidIsoDate(widget.value) ? isoToLocalDate(widget.value) : widget.initial;

  @override
  Widget build(BuildContext context) {
    final chosen = widget.value.isNotEmpty && isValidIsoDate(widget.value);
    final short = MediaQuery.sizeOf(context).height < 700;
    final top = widget.safeTop ? MediaQuery.paddingOf(context).top : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final header = Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: AppColors.nav, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
        padding: EdgeInsets.fromLTRB(AppSpace.xl, top + AppSpace.sm, AppSpace.xl, AppSpace.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.leading != null) widget.leading!,
          Semantics(header: true, child: Text(widget.title, style: AppText.h1.copyWith(color: Colors.white))),
          const SizedBox(height: 6),
          Text(widget.description, style: AppText.small.copyWith(color: AppColors.onDarkMuted, fontSize: 14, height: 1.45)),
          SizedBox(height: short ? 14 : 22),
          _BigDate(date: _preview, chosen: chosen),
        ]),
      );
    final bodyChildren = <Widget>[
            WheelDateSelector(
              value: chosen ? isoToLocalDate(widget.value) : null,
              initial: widget.initial,
              min: widget.min,
              max: widget.max,
              showReadout: false,
              compact: short,
              onPreview: (d) {
                if (d != _preview) setState(() => _preview = d);
              },
              onChanged: (d) => widget.onChanged(dateToIso(d)),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: widget.error != null
                  ? Semantics(
                      key: const ValueKey('err'),
                      liveRegion: true,
                      child: Row(children: [
                        const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.danger),
                        const SizedBox(width: 8),
                        Expanded(child: Text(widget.error!, style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600))),
                      ]),
                    )
                  : (widget.hint != null ? Text(widget.hint!, key: const ValueKey('hint'), style: AppText.small) : const SizedBox.shrink(key: ValueKey('none'))),
            ),
    ];
    return ColoredBox(
      color: AppColors.pageBg,
      child: Column(children: [
      Expanded(
        child: short
            ? ListView(padding: EdgeInsets.zero, children: [header, Padding(padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: bodyChildren))])
            : Column(children: [
                header,
                Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md), children: bodyChildren)),
              ]),
      ),
      Container(
        color: AppColors.pageBg,
        padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.lg + bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: widget.actions),
      ),
    ]));
  }
}

/// Large live preview inside the navy header: weekday, day (56), month (22) and year (18). Each part rolls when it
/// changes. Dimmed while no date has been chosen yet.
class _BigDate extends StatelessWidget {
  const _BigDate({required this.date, required this.chosen});
  final DateTime date;
  final bool chosen;

  Widget _roll(String text, TextStyle style, {Alignment alignment = Alignment.centerLeft}) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.35), end: Offset.zero).animate(a), child: child)),
        layoutBuilder: (cur, prev) => Stack(alignment: alignment, children: [...prev, if (cur != null) cur]),
        child: FittedBox(key: ValueKey(text), fit: BoxFit.scaleDown, alignment: alignment, child: Text(text, style: style)),
      );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      label: chosen ? 'Selected date ${_weekdays[date.weekday - 1]} ${formatLong(dateToIso(date))}' : 'No date chosen yet. Roll the wheels to choose.',
      child: ExcludeSemantics(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: chosen ? 1 : 0.55,
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(
              width: 92,
              height: 64,
              child: _roll('${date.day}'.padLeft(2, '0'), const TextStyle(fontFamily: AppText.family, fontSize: 56, height: 1.0, fontWeight: FontWeight.w800, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(chosen ? _weekdays[date.weekday - 1].toUpperCase() : 'NOT SET YET', style: AppText.label.copyWith(color: _periwinkle)),
                const SizedBox(height: 2),
                SizedBox(height: 30, child: _roll(_months[date.month - 1], const TextStyle(fontFamily: AppText.family, fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white))),
                SizedBox(height: 24, child: _roll('${date.year}', TextStyle(fontFamily: AppText.family, fontSize: 18, height: 1.2, fontWeight: FontWeight.w600, color: Colors.white.withOpacity(0.78)))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
