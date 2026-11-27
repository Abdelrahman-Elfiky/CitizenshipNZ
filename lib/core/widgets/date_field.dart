import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import '../../features/calculator/services/dates.dart';
import 'wheel_date_picker.dart';

/// A labelled, always-visible date selector (see [WheelDateSelector]). Nothing has to be tapped to open it: the wheels
/// are on the page and the value updates as they roll. The wheels enforce month lengths, leap years and the
/// [minDate]..[maxDate] range, so any value reported is a valid ISO calendar date; callers apply their own business
/// rules (for example "not in the future") through those bounds and [error].
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.placeholder = 'Roll the wheels to choose a date',
    this.minDate,
    this.maxDate,
    this.initialPickerDate,
    this.error,
    this.hint,
    this.compact = false,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String placeholder;
  final DateTime? minDate;
  final DateTime? maxDate;
  final DateTime? initialPickerDate;
  final String? error;
  final String? hint;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    final min = minDate ?? DateTime(1990);
    final max = maxDate ?? DateTime.now().add(const Duration(days: 365 * 10));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(header: true, child: Text(label.toUpperCase(), style: AppText.label)),
      const SizedBox(height: 10),
      AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: hasError ? const Color(0xFFFFF8F8) : AppColors.field,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          border: Border.all(color: hasError ? AppColors.danger : AppColors.line, width: hasError ? 1.5 : 1),
        ),
        child: WheelDateSelector(
          value: value.isNotEmpty && isValidIsoDate(value) ? isoToLocalDate(value) : null,
          initial: initialPickerDate ?? DateTime.now(),
          min: min,
          max: max,
          compact: compact,
          unsetLabel: placeholder,
          onChanged: (d) => onChanged(dateToIso(d)),
        ),
      ),
      if (hasError)
        Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(error!, style: AppText.small.copyWith(color: AppColors.danger))))
      else if (hint != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(hint!, style: AppText.small)),
    ]);
  }
}
