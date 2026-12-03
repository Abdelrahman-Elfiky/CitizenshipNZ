import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import 'motion.dart';

/// Animated checkbox visual; the parent row is the tap target.
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({super.key, required this.checked, this.size = 26});
  final bool checked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dur = reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return AnimatedContainer(
      duration: dur,
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: checked ? AppColors.brand : AppColors.field,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: checked ? AppColors.brand : const Color(0xFFB8C2D0),
            width: 2),
      ),
      child: AnimatedScale(
        scale: checked ? 1 : 0.3,
        duration: dur,
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: checked ? 1 : 0,
          duration: dur,
          child:
              Icon(Icons.check_rounded, size: size * 0.7, color: Colors.white),
        ),
      ),
    );
  }
}

class AppChip extends StatelessWidget {
  const AppChip(
      {super.key,
      required this.label,
      required this.active,
      required this.onTap,
      this.count});
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        selected: active,
        button: true,
        label: label,
        child: PressScale(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: active ? AppColors.brand : AppColors.surface,
              borderRadius: BorderRadius.circular(99),
              border:
                  Border.all(color: active ? AppColors.brand : AppColors.line),
            ),
            child: Text(count == null ? label : '$label  $count',
                style: AppText.bodyStrong.copyWith(
                    fontSize: 14,
                    color: active ? Colors.white : AppColors.body)),
          ),
        ),
      );
}

class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: children.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Center(child: children[i]),
        ),
      );
}

class SearchField extends StatefulWidget {
  const SearchField(
      {super.key,
      required this.hint,
      required this.onChanged,
      this.initial = ''});
  final String hint;
  final ValueChanged<String> onChanged;
  final String initial;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
        textInputAction: TextInputAction.search,
        autocorrect: false,
        style: AppText.body.copyWith(color: AppColors.text, fontSize: 16),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle:
              AppText.body.copyWith(color: AppColors.faint, fontSize: 16),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.muted),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                  onPressed: () {
                    _c.clear();
                    setState(() {});
                    widget.onChanged('');
                  },
                ),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
              borderSide: const BorderSide(color: AppColors.line)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
              borderSide: const BorderSide(color: AppColors.line)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
              borderSide: const BorderSide(color: AppColors.brand, width: 1.5)),
        ),
      );
}

class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged});
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: const Color(0xFFE9EDF3),
            borderRadius: BorderRadius.circular(AppRadii.md)),
        child: Row(children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                container: true,
                selected: v == value,
                button: true,
                label: label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                          v == value ? AppColors.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadii.md - 3),
                    ),
                    child: Text(label,
                        style: AppText.bodyStrong.copyWith(
                            fontSize: 14,
                            color: v == value
                                ? AppColors.brand
                                : AppColors.muted)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Single-line text input in the app's field style, with an inline error line.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.error,
    this.keyboard,
    this.capitalization = TextCapitalization.none,
    this.action,
    this.onChanged,
    this.autocorrect = true,
    this.obscure = false,
    this.suffix,
    this.password = false,
  });
  /// Keeps keyboard suggestions off even while the characters are revealed.
  final bool password;
  final Widget? suffix;
  /// A password field: characters hidden, no suggestions.
  final bool obscure;
  final bool autocorrect;
  final TextEditingController controller;
  final String hint;
  final String? error;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: BorderSide(
            color: error != null ? AppColors.danger : AppColors.line));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: controller,
        keyboardType: keyboard,
        textCapitalization: capitalization,
        textInputAction: action,
        autocorrect: autocorrect && !obscure,
        obscureText: obscure,
        enableSuggestions: !obscure && !password,
        onChanged: onChanged,
        style: AppText.body.copyWith(color: AppColors.text, fontSize: 16),
        decoration: InputDecoration(
          hintText: hint,
          suffixIcon: suffix,
          hintStyle:
              AppText.body.copyWith(color: AppColors.faint, fontSize: 16),
          filled: true,
          fillColor: AppColors.field,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: border,
          enabledBorder: border,
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
              borderSide: BorderSide(
                  color: error != null ? AppColors.danger : AppColors.brand,
                  width: 1.5)),
        ),
      ),
      if (error != null)
        Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
                liveRegion: true,
                child: Text(error!,
                    style: AppText.small.copyWith(color: AppColors.danger)))),
    ]);
  }
}
