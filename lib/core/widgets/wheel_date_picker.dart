import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import '../../features/calculator/services/dates.dart';
import '../utils/wheel_date_logic.dart';
import 'motion.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// An always-visible, lock-inspired date selector: three vertically rolling number wheels (day, month, year) in a
/// recessed brass-free navy housing with a lit selection window. There is nothing to open or confirm: the date
/// changes as the wheels roll and is always a real calendar date inside [min]..[max] (31 April rolls to 30 April,
/// 29 February only exists in leap years, and dates outside the bounds roll to the nearest allowed day).
///
/// [value] null means "not chosen yet": the wheels rest on [initial] with a quiet window and [onChanged] fires
/// on the user's first roll. [compact] shows three rows instead of five, for screens with several selectors.
class WheelDateSelector extends StatefulWidget {
  const WheelDateSelector({
    super.key,
    required this.value,
    required this.initial,
    required this.min,
    required this.max,
    required this.onChanged,
    this.compact = false,
    this.unsetLabel = 'Roll the wheels to choose a date',
    this.label,
    this.itemExtent = 44,
  });

  /// Height of one wheel row (layout only).
  final double itemExtent;

  final DateTime? value;
  final DateTime initial;
  final DateTime min;
  final DateTime max;
  final ValueChanged<DateTime> onChanged;
  final bool compact;

  final String unsetLabel;

  /// The field's name (for example "Left NZ"), shown inside the wheel box below the wheels.
  final String? label;

  @override
  State<WheelDateSelector> createState() => _WheelDateSelectorState();
}

class _WheelDateSelectorState extends State<WheelDateSelector> {
  late int _y, _m, _d;
  late final FixedExtentScrollController _dayC, _monthC, _yearC;
  late int _minYear;
  late bool _chosen = widget.value != null;
  WheelDate? _emitted;

  /// Number of wheel scrolls in progress (started, not yet ended).
  int _active = 0;

  double get _extent => widget.itemExtent;
  DateTime get _min => DateTime(widget.min.year, widget.min.month, widget.min.day);
  DateTime get _max => DateTime(widget.max.year, widget.max.month, widget.max.day);
  WheelDate get _current => normalizeWheelDate(_y, _m, _d, min: _min, max: _max);

  @override
  void initState() {
    super.initState();
    _minYear = _min.year;
    final s = widget.value ?? widget.initial;
    final n = normalizeWheelDate(s.year, s.month, s.day, min: _min, max: _max);
    _y = n.year;
    _m = n.month;
    _d = n.day;
    if (widget.value != null) _emitted = n;
    _dayC = FixedExtentScrollController(initialItem: _d - 1);
    _monthC = FixedExtentScrollController(initialItem: _m - 1);
    _yearC = FixedExtentScrollController(initialItem: _y - _minYear);
  }

  @override
  void didUpdateWidget(WheelDateSelector old) {
    super.didUpdateWidget(old);
    final boundsChanged = old.min != widget.min || old.max != widget.max;
    final v = widget.value;
    final valueChanged = v != null && (old.value == null || old.value != v) && !(v.year == _current.year && v.month == _current.month && v.day == _current.day);
    if (v != null) _chosen = true;
    if (!boundsChanged && !valueChanged) return;
    if (boundsChanged && _min.year != _minYear) {
      // the year wheel is indexed from the minimum year; keep it on the same year after the range moves
      _minYear = _min.year;
    }
    final src = valueChanged ? v : DateTime(_y, _m, _d);
    final n = normalizeWheelDate(src.year, src.month, src.day, min: _min, max: _max);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _y = n.year;
      _m = n.month;
      _d = n.day;
      _jump(n);
      setState(() {});
      // a selected date pushed by new bounds (e.g. return date before departure) is reported so the caller stays valid
      if (_chosen && _emitted != n && boundsChanged) _emit(n);
    });
  }

  void _jump(WheelDate n) {
    final dur = reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 300);
    void go(FixedExtentScrollController c, int item) {
      if (!c.hasClients) return;
      if (dur == Duration.zero) {
        c.jumpToItem(item);
      } else {
        c.animateToItem(item, duration: dur, curve: Curves.easeOutCubic);
      }
    }

    go(_yearC, n.year - _minYear);
    go(_monthC, n.month - 1);
    go(_dayC, n.day - 1);
  }

  @override
  void dispose() {
    _dayC.dispose();
    _monthC.dispose();
    _yearC.dispose();
    super.dispose();
  }

  void _emit(WheelDate n) {
    if (_emitted == n) return;
    _emitted = n;
    widget.onChanged(n.toDateTime());
  }

  /// A wheel moved: record it, and report the (normalised) date once the user has taken control.
  void _moved() {
    // While a wheel is rolling only the live preview updates; the parent hears about the date once the wheels settle,
    // so listeners (validation, the trip-impact preview) run once per gesture instead of once per tick.
    if (_chosen && _active == 0) _emit(_current);
    setState(() {});
  }

  /// A wheel stopped: if the combination is not a real date, roll the wheels to the nearest valid one.
  void _settle() {
    if (_active > 0) _active--;
    final n = _current;
    final dur = reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 260);
    void roll(FixedExtentScrollController c, int item, int now) {
      if (item != now && c.hasClients) c.animateToItem(item, duration: dur, curve: Curves.easeOutCubic);
    }

    roll(_yearC, n.year - _minYear, _y - _minYear);
    roll(_monthC, n.month - 1, _m - 1);
    roll(_dayC, n.day - 1, _d - 1);
    if (_active == 0 && _chosen) _emit(n);
  }

  void _userTook() {
    if (_chosen) return;
    _chosen = true;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    final dt = cur.toDateTime();
    final years = _max.year - _minYear + 1;
    final h = _extent * (widget.compact ? 3 : 5);
    // The wheels are the whole control: no title, readout or column headings above them. What each column is, and the
    // field's name where there is one, sit inside the same box underneath.
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: h,
        child: NotificationListener<ScrollStartNotification>(
          onNotification: (n) {
            _active++;
            if (n.dragDetails != null) _userTook();
            return false;
          },
          child: Stack(children: [
            // the lit selection window
            Align(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: _extent,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: _chosen ? Border.all(color: AppColors.brandLine) : null,
                ),
              ),
            ),
            Row(children: [
              Expanded(
                flex: 10,
                child: _Wheel(
                  label: 'Day',
                  extent: _extent,
                  controller: _dayC,
                  count: 31,
                  selected: _d - 1,
                  text: (i) => '${i + 1}'.padLeft(2, '0'),
                  disabled: (i) => !isDayAllowed(_y, _m, i + 1, _min, _max),
                  onChanged: (i) {
                    _d = i + 1;
                    HapticFeedback.selectionClick();
                    _moved();
                  },
                  onEnd: _settle,
                  onStep: _userTook,
                ),
              ),
              const _Divider(),
              Expanded(
                flex: 10,
                child: _Wheel(
                  label: 'Month',
                  extent: _extent,
                  controller: _monthC,
                  count: 12,
                  selected: _m - 1,
                  text: (i) => '${i + 1}'.padLeft(2, '0'),
                  disabled: (i) => !isMonthAllowed(_y, i + 1, _min, _max),
                  onChanged: (i) {
                    _m = i + 1;
                    HapticFeedback.selectionClick();
                    _moved();
                  },
                  onEnd: _settle,
                  onStep: _userTook,
                ),
              ),
              const _Divider(),
              Expanded(
                flex: 14,
                child: _Wheel(
                  label: 'Year',
                  extent: _extent,
                  controller: _yearC,
                  count: years,
                  selected: _y - _minYear,
                  text: (i) => '${_minYear + i}',
                  disabled: (_) => false,
                  onChanged: (i) {
                    _y = _minYear + i;
                    HapticFeedback.selectionClick();
                    _moved();
                  },
                  onEnd: _settle,
                  onStep: _userTook,
                ),
              ),
            ]),
            // depth: the wheels fade into the housing above and below
            Positioned(top: 0, left: 0, right: 0, height: _extent * 1.4, child: const IgnorePointer(child: _Fade(top: true))),
            Positioned(bottom: 0, left: 0, right: 0, height: _extent * 1.4, child: const IgnorePointer(child: _Fade(top: false))),
          ]),
        ),
      ),
      _Caption(date: dt, chosen: _chosen, unsetLabel: widget.unsetLabel, label: widget.label),
      ]),
    );
  }
}

/// Under the wheels, inside their box: which column is which, then the field's name and, until the person has
/// rolled a wheel, a prompt. Screen readers hear the full chosen date from here.
class _Caption extends StatelessWidget {
  const _Caption({required this.date, required this.chosen, required this.unsetLabel, this.label});
  final String? label;
  final DateTime date;
  final bool chosen;
  final String unsetLabel;

  @override
  Widget build(BuildContext context) {
    final spoken = chosen ? 'Selected date ${_weekdays[date.weekday - 1]}, ${formatLong(dateToIso(date))}' : unsetLabel;
    final lines = [if (label != null) label!.toUpperCase(), if (!chosen) unsetLabel];
    return Semantics(
      liveRegion: true,
      container: true,
      label: label == null ? spoken : '$label. $spoken',
      child: ExcludeSemantics(
        child: Container(
          decoration: const BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.line))),
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const _FormatRow(),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Text(line, textAlign: TextAlign.center, style: AppText.label.copyWith(color: AppColors.muted)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// The "/" between the day, month and year wheels.
class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => const SizedBox(
        width: _slashWidth,
        child: Center(child: Text('/', style: TextStyle(fontFamily: AppText.family, fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.faint))),
      );
}

const _slashWidth = 14.0;

/// "DD / MM / YYYY", aligned with the wheel columns (the website's date fields use the same order).
class _FormatRow extends StatelessWidget {
  const _FormatRow();

  @override
  Widget build(BuildContext context) {
    Widget cell(String code, int flex) => Expanded(
          flex: flex,
          child: Text(code, textAlign: TextAlign.center, style: AppText.label.copyWith(color: AppColors.nav, fontSize: 11)),
        );
    const gap = SizedBox(width: _slashWidth);
    return Row(children: [cell('DD', 10), gap, cell('MM', 10), gap, cell('YYYY', 14)]);
  }
}

class _Fade extends StatelessWidget {
  const _Fade({required this.top});
  final bool top;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [AppColors.surface, AppColors.surface.withOpacity(0)],
          ),
        ),
      );
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.label,
    required this.extent,
    required this.controller,
    required this.count,
    required this.selected,
    required this.text,
    required this.disabled,
    required this.onChanged,
    required this.onEnd,
    required this.onStep,
  });

  final String label;
  final double extent;
  final FixedExtentScrollController controller;
  final int count;
  final int selected;
  final String Function(int) text;
  final bool Function(int) disabled;
  final ValueChanged<int> onChanged;
  final VoidCallback onEnd;
  final VoidCallback onStep;

  void _step(int delta) {
    onStep();
    final target = (selected + delta).clamp(0, count - 1);
    if (controller.hasClients) controller.animateToItem(target, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Semantics(
      container: true,
      label: '$label wheel',
      value: text(selected),
      increasedValue: text((selected + 1).clamp(0, count - 1)),
      decreasedValue: text((selected - 1).clamp(0, count - 1)),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: Stack(children: [
        NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            onEnd();
            return false;
          },
          child: ExcludeSemantics(
            child: ListWheelScrollView.useDelegate(
              key: ValueKey('wheel-${label.toLowerCase()}'),
              controller: controller,
              itemExtent: extent,
              diameterRatio: 2.2,
              perspective: 0.003,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: onChanged,
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: count,
                builder: (context, i) => _WheelItem(text: text(i), distance: (i - selected).abs(), disabled: disabled(i)),
              ),
            ),
          ),
        ),
      ]),
    ));
  }
}

class _WheelItem extends StatelessWidget {
  const _WheelItem({required this.text, required this.distance, required this.disabled});
  final String text;
  final int distance;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final sel = distance == 0;
    final opacity = (switch (distance) { 0 => 1.0, 1 => 0.55, _ => 0.25 }) * (disabled ? 0.4 : 1);
    return Center(
      child: AnimatedScale(
        scale: sel ? 1.08 : 1,
        duration: const Duration(milliseconds: 140),
        child: AnimatedOpacity(
          opacity: opacity,
          duration: const Duration(milliseconds: 140),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppText.family,
                fontSize: sel ? 20 : (distance == 1 ? 16 : 14),
                height: 1.1,
                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
