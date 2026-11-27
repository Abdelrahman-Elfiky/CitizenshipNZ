import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import 'motion.dart';

enum ButtonKind { primary, secondary, soft, ghost, danger, light }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = ButtonKind.primary,
    this.icon,
    this.trailingIcon,
    this.compact = false,
    this.fullWidth = true,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool compact;
  final bool fullWidth;
  final bool loading;

  ({Color bg, Color fg, Color? border}) get _p => switch (kind) {
        ButtonKind.primary => (
            bg: AppColors.nav,
            fg: Colors.white,
            border: null
          ),
        ButtonKind.secondary => (
            bg: AppColors.surface,
            fg: AppColors.text,
            border: AppColors.line
          ),
        ButtonKind.soft => (
            bg: AppColors.brandSoft,
            fg: AppColors.brand,
            border: null
          ),
        ButtonKind.ghost => (
            bg: Colors.transparent,
            fg: AppColors.brand,
            border: null
          ),
        ButtonKind.danger => (
            bg: AppColors.dangerSoft,
            fg: AppColors.danger,
            border: null
          ),
        ButtonKind.light => (bg: Colors.white, fg: AppColors.nav, border: null),
      };

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final enabled = onPressed != null && !loading;
    final primary = kind == ButtonKind.primary;
    final chipped = primary && (trailingIcon != null || loading);
    final h = compact ? 44.0 : 56.0;
    final chip = h - 12;
    final labelText = Text(label,
        maxLines: 2,
        textAlign: chipped ? TextAlign.left : TextAlign.center,
        style: AppText.button.copyWith(color: p.fg, fontSize: compact ? 14 : 16));
    final Widget content;
    if (chipped) {
      content = Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20, color: p.fg), const SizedBox(width: 8)],
          if (fullWidth) Expanded(child: labelText) else ...[Flexible(child: labelText), const SizedBox(width: 14)],
          Container(
            width: chip,
            height: chip,
            decoration: const BoxDecoration(color: AppColors.brand, shape: BoxShape.circle),
            child: loading
                ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                : Icon(trailingIcon, size: 18, color: Colors.white),
          ),
        ],
      );
    } else {
      content = Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loading)
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: p.fg))
          else if (icon != null)
            Icon(icon, size: 20, color: p.fg),
          if (loading || icon != null) const SizedBox(width: 8),
          Flexible(child: labelText),
          if (trailingIcon != null && !loading) ...[const SizedBox(width: 8), Icon(trailingIcon, size: 20, color: p.fg)],
        ],
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: fullWidth ? null : 1,
      heightFactor: 1,
      child: PressScale(
        onTap: enabled
            ? () {
                if (kind == ButtonKind.primary || kind == ButtonKind.danger) HapticFeedback.lightImpact();
                onPressed!();
              }
            : null,
        enabled: enabled,
        semanticLabel: label,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: enabled || loading ? 1 : 0.45,
          child: Container(
            constraints: BoxConstraints(minHeight: h, minWidth: fullWidth ? double.infinity : 0),
            padding: EdgeInsets.fromLTRB(chipped ? (compact ? 16 : 22) : (compact ? 16 : 20), 6, chipped ? 6 : (compact ? 16 : 20), 6),
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(99),
              border: p.border != null ? Border.all(color: p.border!) : null,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
